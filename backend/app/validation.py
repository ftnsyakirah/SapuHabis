import os
import re

from fastapi import HTTPException
from starlette.datastructures import UploadFile

from .config import settings

ACCOUNT_TYPES = {"food_business", "charity"}

# Must match the `key` values of each DocSpec in Flutter (auth/account_type.dart).
REQUIRED_DOCS = {
    "food_business": [
        "ssm_certificate",
        "business_licence",
        "owner_id",
        "halal_certificate", 
    ],
    "charity": [
        "registration_certificate",
        "proof_of_address",
        "representative_id",
        "authorisation_letter",
    ],
}

TEXT_FIELDS = {
    "company_name": ("Company / organisation name", 255),
    "registration_no": ("Registration number", 60),
    "business_type": ("Business / organisation type", 120),
    "address": ("Address", 500),
    "contact_person": ("Contact person", 150),
}

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")
PHONE_RE = re.compile(r"^(\+?60|0)\d{8,10}$")

# First bytes of real PDF / PNG / JPEG files (we trust these, not the file name).
MAGIC = [
    (b"%PDF-", "application/pdf", ".pdf"),
    (b"\x89PNG\r\n\x1a\n", "image/png", ".png"),
    (b"\xff\xd8\xff", "image/jpeg", ".jpg"),
]


def _text(form, key: str) -> str:
    value = form.get(key)
    return value.strip() if isinstance(value, str) else ""


def clean_fields(form) -> dict:
    errors: dict[str, str] = {}
    data: dict[str, str] = {}

    account_type = _text(form, "account_type")
    if account_type not in ACCOUNT_TYPES:
        errors["account_type"] = "Invalid account type"
    data["account_type"] = account_type

    for key, (label, max_len) in TEXT_FIELDS.items():
        value = _text(form, key)
        if not value:
            errors[key] = f"{label} is required"
        elif len(value) > max_len:
            errors[key] = f"{label} is too long"
        data[key] = value

    phone = _text(form, "phone")
    if not PHONE_RE.match(re.sub(r"[\s\-]", "", phone)):
        errors["phone"] = "Enter a valid Malaysian phone number"
    data["phone"] = phone

    email = _text(form, "email").lower()
    if not EMAIL_RE.match(email) or len(email) > 255:
        errors["email"] = "Enter a valid email address"
    data["email"] = email

    password = form.get("password")
    password = password if isinstance(password, str) else ""
    if len(password) < 8 or len(password) > 128:
        errors["password"] = "Password must be 8 to 128 characters"
    elif not re.search(r"[A-Za-z]", password) or not re.search(r"\d", password):
        errors["password"] = "Password must include letters and numbers"
    data["password"] = password

    if errors:
        raise HTTPException(status_code=422, detail=errors)
    return data


def _sniff(content: bytes):
    for magic, content_type, ext in MAGIC:
        if content.startswith(magic):
            return content_type, ext
    return None


async def read_documents(form, account_type: str) -> list[dict]:
    errors: dict[str, str] = {}
    docs: list[dict] = []

    for key in REQUIRED_DOCS[account_type]:
        upload = form.get(key)
        if not isinstance(upload, UploadFile) or not upload.filename:
            errors[key] = "This document is required"
            continue

        content = await upload.read(settings.max_file_bytes + 1)
        if not content:
            errors[key] = "The file is empty"
        elif len(content) > settings.max_file_bytes:
            errors[key] = "The file is larger than 5 MB"
        else:
            kind = _sniff(content)
            if kind is None:
                errors[key] = "Only PDF, JPG or PNG files are allowed"
            else:
                docs.append(
                    {
                        "key": key,
                        "original_name": os.path.basename(upload.filename)[:255],
                        "content_type": kind[0],
                        "ext": kind[1],
                        "content": content,
                    }
                )

    if errors:
        raise HTTPException(status_code=422, detail=errors)
    return docs
