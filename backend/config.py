from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    groq_api_key: str = ""
    gemini_api_key: str = ""
    elevenlabs_api_key: str = ""
    elevenlabs_voice_id: str = ""

    whisper_model: str = "large-v3-turbo"  # large-v3-turbo veya large-v3
    mock_tts: bool = False

    max_audio_mb: int = 10
    min_audio_sec: float = 0.5
    request_timeout_sec: int = 15

    media_dir: str = "media"
    media_ttl_sec: int = 600  # 10 dk sonra eski MP3'leri sil

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
