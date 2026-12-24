from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str
    supabase_url: str
    supabase_secret_key: str
    jwt_secret: str
    jwt_expire_minutes: int = 60 * 24  # 1 day
    upload_dir: str = "uploads"
    max_file_bytes: int = 5 * 1024 * 1024        # 5 MB per document
    max_request_bytes: int = 25 * 1024 * 1024    # whole request


settings = Settings()
