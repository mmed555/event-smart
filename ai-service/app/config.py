"""Runtime configuration loaded from environment variables / .env."""

from functools import lru_cache

from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

from app.constants import AiProvider


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    ai_provider: AiProvider = AiProvider.LOCAL
    ai_internal_key: SecretStr | None = None
    gemini_api_key: SecretStr | None = None
    gemini_model: str = "gemini-2.0-flash"
    gemini_base_url: str = "https://generativelanguage.googleapis.com/v1beta"
    external_timeout_seconds: float = 10.0
    log_level: str = "INFO"

    @property
    def external_enabled(self) -> bool:
        """External engine is used only when selected AND a key is configured."""
        return (
            self.ai_provider == AiProvider.EXTERNAL
            and self.gemini_api_key is not None
            and bool(self.gemini_api_key.get_secret_value())
        )


@lru_cache
def get_settings() -> Settings:
    return Settings()
