"""
POS System API Server
FastAPI server for Point of Sale system data management
"""
from fastapi import FastAPI, HTTPException, Header
from fastapi.middleware.cors import CORSMiddleware
from typing import Optional, Any
import json
import os
from pathlib import Path
import uvicorn

from config.settings import settings
from config.database import get_database_path, ensure_app_directory

app = FastAPI(
    title="POS System API",
    description="API server for Point of Sale system",
    version="1.0.0"
)

# CORS middleware for Flutter web support
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # In production, specify your Flutter app domains
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
async def root():
    """Health check endpoint"""
    return {
        "status": "ok",
        "message": "POS System API is running",
        "version": "1.0.0"
    }


@app.get("/{app_id}/{filename}")
async def get_file(
    app_id: str,
    filename: str,
    x_api_key: Optional[str] = Header(None, alias="X-API-Key")
):
    """
    Get JSON file content
    Endpoint: GET /{app_id}/{filename}
    """
    try:
        # Validate API key if configured
        if settings.API_KEY and x_api_key != settings.API_KEY:
            raise HTTPException(status_code=401, detail="Invalid API key")
        
        # Ensure app directory exists
        app_dir = ensure_app_directory(app_id)
        
        # Get file path
        file_path = app_dir / filename
        
        # Check if file exists
        if not file_path.exists():
            # Return empty array or null based on file type
            if filename.endswith('.json'):
                # Try to determine if it should be array or object
                # Default to empty array for most files
                return []
            return None
        
        # Read and return file content
        with open(file_path, 'r', encoding='utf-8') as f:
            content = json.load(f)
            return content
            
    except json.JSONDecodeError:
        raise HTTPException(status_code=500, detail="Invalid JSON in file")
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@app.post("/{app_id}/{filename}")
async def save_file_post(
    app_id: str,
    filename: str,
    data: Any,
    x_api_key: Optional[str] = Header(None, alias="X-API-Key")
):
    """
    Save JSON file content (POST method)
    Endpoint: POST /{app_id}/{filename}
    """
    try:
        # Validate API key if configured
        if settings.API_KEY and x_api_key != settings.API_KEY:
            raise HTTPException(status_code=401, detail="Invalid API key")
        
        # Ensure app directory exists
        app_dir = ensure_app_directory(app_id)
        
        # Get file path
        file_path = app_dir / filename
        
        # Write file
        with open(file_path, 'w', encoding='utf-8') as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
        
        return {
            "status": "success",
            "message": f"File {filename} saved successfully",
            "app_id": app_id,
            "filename": filename
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@app.put("/{app_id}/{filename}")
async def save_file_put(
    app_id: str,
    filename: str,
    data: Any,
    x_api_key: Optional[str] = Header(None, alias="X-API-Key")
):
    """
    Save JSON file content (PUT method)
    Endpoint: PUT /{app_id}/{filename}
    """
    try:
        # Validate API key if configured
        if settings.API_KEY and x_api_key != settings.API_KEY:
            raise HTTPException(status_code=401, detail="Invalid API key")
        
        # Ensure app directory exists
        app_dir = ensure_app_directory(app_id)
        
        # Get file path
        file_path = app_dir / filename
        
        # Write file
        with open(file_path, 'w', encoding='utf-8') as f:
            json.dump(data, f, indent=2, ensure_ascii=False)
        
        return {
            "status": "success",
            "message": f"File {filename} saved successfully",
            "app_id": app_id,
            "filename": filename
        }
        
    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))


@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {"status": "healthy"}


if __name__ == "__main__":
    uvicorn.run(
        "main:app",
        host=settings.HOST,
        port=settings.PORT,
        reload=settings.DEBUG,
        log_level="info"
    )
