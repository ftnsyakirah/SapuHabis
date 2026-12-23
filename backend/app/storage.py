from supabase import create_client

from .config import settings


BUCKET = "verification-documents"

supabase = create_client(
    settings.supabase_url,
    settings.supabase_secret_key,
)


def upload_document(path: str, content: bytes, content_type: str) -> str:
    """Upload a document to private Supabase Storage."""
    supabase.storage.from_(BUCKET).upload(
        path=path,
        file=content,
        file_options={
            "content-type": content_type,
            "upsert": "false",
        },
    )
    return path


def delete_document(path: str) -> None:
    """Remove an uploaded document."""
    supabase.storage.from_(BUCKET).remove([path])
