import uuid

from .db import pool
from .security import hash_password
from .storage import upload_document, delete_document


def save_registration(data: dict, docs: list[dict]) -> dict:
    """Register a user and upload verification documents."""
    password_hash = hash_password(data["password"])
    uploaded_paths: list[str] = []

    try:
        with pool.connection() as conn:
            user_id = conn.execute(
                """
                INSERT INTO users
                    (email, password_hash, account_type, contact_person, phone)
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
                INSERT INTO organisations
                    (user_id, name, registration_no, org_type, address)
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

            for doc in docs:
                path = (
                    f"{user_id}/"
                    f"{doc['key']}_{uuid.uuid4().hex}{doc['ext']}"
                )

                upload_document(
                    path,
                    doc["content"],
                    doc["content_type"],
                )
                uploaded_paths.append(path)

                conn.execute(
                    """
                    INSERT INTO documents
                        (organisation_id, doc_key, original_name,
                         stored_path, content_type, size_bytes)
                    VALUES (%s, %s, %s, %s, %s, %s)
                    """,
                    (
                        org_id,
                        doc["key"],
                        doc["original_name"],
                        path,
                        doc["content_type"],
                        len(doc["content"]),
                    ),
                )

        return {
            "user_id": user_id,
            "organisation_id": org_id,
        }

    except Exception:
        for path in uploaded_paths:
            try:
                delete_document(path)
            except Exception:
                # Preserve the original registration error.
                # Failed cleanup should be logged and retried.
                import logging
                logging.exception(
                    "Failed to clean up uploaded document: %s",
                    path,
                )
        raise