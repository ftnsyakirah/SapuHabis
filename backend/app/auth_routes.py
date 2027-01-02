from typing import Optional

from fastapi import APIRouter, HTTPException, Request
from fastapi.concurrency import run_in_threadpool
from psycopg import errors
from pydantic import BaseModel

from .db import pool
from .security import create_access_token, verify_password
from .services import save_registration
from .validation import clean_fields, read_documents

router = APIRouter(prefix="/api", tags=["auth"])


@router.post("/register", status_code=201)
async def register(request: Request):
    form = await request.form()
    try:
        data = clean_fields(form)
        docs = await read_documents(form, data["account_type"])
        try:
            # Database + disk work is blocking, so run it in a worker thread.
            result = await run_in_threadpool(save_registration, data, docs)
        except errors.UniqueViolation:
            raise HTTPException(
                status_code=409, detail="An account with this email already exists"
            )
    finally:
        await form.close()

    return {
        "message": "Submitted for verification",
        "verification_status": "pending",
        **result,
    }


class LoginBody(BaseModel):
    email: str
    password: str
    account_type: Optional[str] = None


@router.post("/login")
def login(body: LoginBody):
    with pool.connection() as conn:
        row = conn.execute(
            """
            SELECT u.id, u.password_hash, u.account_type, o.verification_status,
                   o.name AS organisation_name
            FROM users u
            LEFT JOIN organisations o ON o.user_id = u.id
            WHERE u.email = %s
            """,
            (body.email.strip().lower(),),
        ).fetchone()

    if row is None or not verify_password(body.password, row["password_hash"]):
        raise HTTPException(status_code=401, detail="Incorrect email or password")

    # Password is correct; make sure they picked the right account type.
    if body.account_type and body.account_type != row["account_type"]:
        actual = (
            "a Food Charity Organization"
            if row["account_type"] == "charity"
            else "a FoodBusiness"
        )
        raise HTTPException(
            status_code=403,
            detail=f"This account is registered as {actual}. "
            "Please go back and choose the correct account type.",
        )

     # Only approved organisations can log in
    if row["verification_status"] != "approved":
        if row["verification_status"] == "rejected":
            raise HTTPException(
                status_code=403,
                detail="Your registration has been rejected. Please contact the administrator."
            )

        raise HTTPException(
            status_code=403,
            detail="Your account is pending admin approval. Please wait for verification."
        )

    return {
        "access_token": create_access_token(row["id"], row["account_type"]),
        "token_type": "bearer",
        "account_type": row["account_type"],
        "verification_status": row["verification_status"],
        "user_id": row["id"],
        "organisation_name": row["organisation_name"],
    }
