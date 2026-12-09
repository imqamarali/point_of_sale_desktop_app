# Quick Start Guide

## Windows

1. **Open Command Prompt or PowerShell in the `apis` folder**

2. **Run the startup script:**
   ```cmd
   start.bat
   ```
   
   This will:
   - Create a virtual environment
   - Install all dependencies
   - Create a `.env` file with default settings
   - Start the API server

3. **The API will be available at:**
   ```
   http://localhost:8000
   ```

## Linux/Mac

1. **Open Terminal in the `apis` folder**

2. **Make the script executable:**
   ```bash
   chmod +x start.sh
   ```

3. **Run the startup script:**
   ```bash
   ./start.sh
   ```

## Manual Setup

1. **Install Python 3.8+** (if not already installed)

2. **Create virtual environment:**
   ```bash
   python -m venv venv
   ```

3. **Activate virtual environment:**
   - Windows: `venv\Scripts\activate`
   - Linux/Mac: `source venv/bin/activate`

4. **Install dependencies:**
   ```bash
   pip install -r requirements.txt
   ```

5. **Create `.env` file:**
   ```env
   HOST=0.0.0.0
   PORT=8000
   DEBUG=True
   API_KEY=
   DATA_DIR=database
   ```

6. **Start the server:**
   ```bash
   python run.py
   ```

## Testing the API

1. **Start the server** (using one of the methods above)

2. **Open a new terminal and run:**
   ```bash
   python test_api.py
   ```

3. **Or test manually with curl:**
   ```bash
   # Health check
   curl http://localhost:8000/health
   
   # Get users (replace APP_ID with your app ID)
   curl http://localhost:8000/APP_ID/users.json
   ```

## Migrating Existing Data

If you have existing JSON files in `lib/database/`, migrate them to the API:

```bash
python migrate_data.py YOUR_APP_ID
```

Example:
```bash
python migrate_data.py pos_1234567890_abc123
```

## Configuring Flutter App

In your Flutter app settings:

1. **Database Source Type**: Set to `api`
2. **API Base URL**: `http://localhost:8000` (or your server URL)
3. **App ID**: Your unique app ID (e.g., `pos_1234567890_abc123`)
4. **API Key**: Leave empty if you didn't set one in `.env`

## Troubleshooting

### Port Already in Use
Change the port in `.env`:
```env
PORT=8001
```

### Module Not Found
Make sure you activated the virtual environment and installed dependencies:
```bash
pip install -r requirements.txt
```

### Permission Errors
On Linux/Mac, ensure the database directory has write permissions:
```bash
chmod -R 755 database/
```

## Next Steps

- Read `README.md` for detailed API documentation
- Configure API key in `.env` for production use
- Update CORS settings in `main.py` for production
- Set up a reverse proxy (nginx) for production deployment
