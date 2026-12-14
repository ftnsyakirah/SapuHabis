import uuid
from pathlib import Path

from .config import settings
from .db import pool
from .security import hash_password


def save_registration(data: dict, docs: list[dict]) -> dict:
    """Insert user + organisation + documents in ONE database transaction.
    If anything fails, the database rolls back and saved files are deleted."""
    password_hash = hash_password(data["password"])
    saved_paths: list[Path] = []

    try:
        with pool.connection() as conn:
            user_id = conn.execute(
                """
                INSERT INTO users (email, password_hash, account_type, contact_person, phone)
                VALUES (%s, %s, %s::account_type, %s, %s)
                RETURNING id
                """,
                (
                    data["email"],
                    password_hash,
                    data["account_type"],
                    data["contact_person"],
                    data["phone"],
                ),
            ).fetchone()["id"]

            org_id = conn.execute(
                """
                INSERT INTO organisations (user_id, name, registration_no, org_type, address)
                VALUES (%s, %s, %s, %s, %s)
                RETURNING id
                """,
                (
                    user_id,
                    data["company_name"],
                    data["registration_no"],
                    data["business_type"],
                    data["address"],
                ),
            ).fetchone()["id"]

            folder = Path(settings.upload_dir) / str(user_id)
            folder.mkdir(parents=True, exist_ok=True)

            for doc in docs:
                path = folder / f"{doc['key']}_{uuid.uuid4().hex}{doc['ext']}"
                path.write_bytes(doc["content"])
                saved_paths.append(path)

                conn.execute(
                    """
                    INSERT INTO documents
                        (organisation_id, doc_key, original_name, stored_path,
                         content_type, size_bytes)
                    VALUES (%s, %s, %s, %s, %s, %s)
                    """,
                    (
                        org_id,
                        doc["key"],
                        doc["original_name"],
                        path.as_posix(),
                        doc["content_type"],
                        len(doc["content"]),
                    ),
                )

        return {"user_id": user_id, "organisation_id": org_id}

    except Exception:
        for path in saved_paths:
            path.unlink(missing_ok=True)
        raise
