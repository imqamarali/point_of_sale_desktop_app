"""
Application settings and configuration
"""
import os
from pathlib import Path
from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    """Application settings"""
    
    # Server configuration
    HOST: str = os.getenv("HOST", "0.0.0.0")
    PORT: int = int(os.getenv("PORT", "8000"))
    DEBUG: bool = os.getenv("DEBUG", "False").lower() == "true"
    
    # API Security
    API_KEY: str = os.getenv("API_KEY", "")  # Leave empty to disable API key auth
    
    # Database/Storage configuration
    DATA_DIR: str = os.getenv("DATA_DIR", "database")
    
    class Config:
        env_file = ".env"
        case_sensitive = True


# Global settings instance
settings = Settings()
