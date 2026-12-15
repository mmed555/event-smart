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
    openrouter_api_key: SecretStr | None = None
    openrouter_model: str = "nvidia/nemotron-3.5-lightning:free"
    openrouter_base_url: str = "https://openrouter.ai/api/v1"
    openrouter_site_url: str = "http://localhost:5173"
    openrouter_app_name: str = "Smart Event AI"
    external_timeout_seconds: float = 15.0
    log_level: str = "INFO"

    @property
    def external_enabled(self) -> bool:
        """External engine is used only when selected AND a matching API key is configured."""
        if self.ai_provider == AiProvider.EXTERNAL:
            return self.gemini_api_key is not None and bool(
                self.gemini_api_key.get_secret_value()
            )
        if self.ai_provider == AiProvider.OPENROUTER:
            return self.openrouter_api_key is not None and bool(
                self.openrouter_api_key.get_secret_value()
            )
        return False


@lru_cache
def get_settings() -> Settings:
    return Settings()
