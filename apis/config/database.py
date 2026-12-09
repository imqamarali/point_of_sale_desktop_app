"""
Database/file storage utilities
"""
from pathlib import Path
from config.settings import settings


def get_database_path() -> Path:
    """Get the base database directory path"""
    base_path = Path(__file__).parent.parent / settings.DATA_DIR
    base_path.mkdir(parents=True, exist_ok=True)
    return base_path


def get_app_directory(app_id: str) -> Path:
    """Get the directory path for a specific app ID"""
    db_path = get_database_path()
    app_dir = db_path / app_id
    return app_dir


def ensure_app_directory(app_id: str) -> Path:
    """Ensure the app directory exists and return its path"""
    app_dir = get_app_directory(app_id)
    app_dir.mkdir(parents=True, exist_ok=True)
    return app_dir
