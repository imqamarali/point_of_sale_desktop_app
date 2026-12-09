# POS System API Server

Python FastAPI server for the Point of Sale system. This API handles all data operations for the Flutter POS application.

## Features

- RESTful API endpoints for JSON file operations
- Multi-tenant support (each app has its own data directory)
- API key authentication (optional)
- CORS support for Flutter web applications
- Automatic directory creation
- JSON file storage per app ID

## Installation

1. **Install Python dependencies:**
   ```bash
   cd apis
   pip install -r requirements.txt
   ```

2. **Configure environment variables:**
   ```bash
   cp .env.example .env
   # Edit .env file with your settings
   ```

## Configuration

Edit `.env` file:

```env
HOST=0.0.0.0          # Server host (0.0.0.0 for all interfaces)
PORT=8000             # Server port
DEBUG=True            # Enable debug mode (auto-reload)
API_KEY=your-key      # API key for authentication (leave empty to disable)
DATA_DIR=database     # Directory to store app data
```

## Running the Server

### Development Mode:
```bash
python main.py
```

Or using uvicorn directly:
```bash
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

### Production Mode:
```bash
uvicorn main:app --host 0.0.0.0 --port 8000 --workers 4
```

## API Endpoints

### Health Check
- `GET /` - API status
- `GET /health` - Health check

### Data Operations

#### Get File (Load JSON)
```
GET /{app_id}/{filename}
Headers:
  X-API-Key: your-api-key (optional if API_KEY is not set)
```

**Example:**
```bash
curl -X GET "http://localhost:8000/pos_1234567890/users.json" \
  -H "X-API-Key: your-api-key"
```

**Response:**
- `200 OK` - Returns JSON array or object
- `401 Unauthorized` - Invalid API key
- `404 Not Found` - File doesn't exist (returns empty array `[]`)

#### Save File (POST)
```
POST /{app_id}/{filename}
Headers:
  X-API-Key: your-api-key (optional)
  Content-Type: application/json
Body: JSON array or object
```

**Example:**
```bash
curl -X POST "http://localhost:8000/pos_1234567890/users.json" \
  -H "X-API-Key: your-api-key" \
  -H "Content-Type: application/json" \
  -d '[{"id": "user1", "name": "John"}]'
```

#### Save File (PUT)
```
PUT /{app_id}/{filename}
Headers:
  X-API-Key: your-api-key (optional)
  Content-Type: application/json
Body: JSON array or object
```

**Example:**
```bash
curl -X PUT "http://localhost:8000/pos_1234567890/users.json" \
  -H "X-API-Key: your-api-key" \
  -H "Content-Type: application/json" \
  -d '[{"id": "user1", "name": "John"}]'
```

## API Structure

The API follows this structure:
```
/{app_id}/{filename}
```

Where:
- `app_id`: Unique identifier for each POS installation (e.g., `pos_1234567890_abc123`)
- `filename`: JSON file name (e.g., `users.json`, `products.json`)

## Data Storage

Data is stored in the following structure:
```
apis/
  database/
    {app_id}/
      users.json
      products.json
      sales_invoices.json
      ...
```

Each app ID has its own directory, ensuring data isolation between different POS installations.

## Supported Files

The API supports all JSON files used by the POS system:
- `users.json`
- `roles.json`
- `permissions.json`
- `products.json`
- `categories.json`
- `warehouses.json`
- `customers.json`
- `sales_invoices.json`
- `pos_billings.json`
- `accounts.json`
- `taxes.json`
- `payment_methods.json`
- `company_profile.json`
- `activity_logs.json`
- And more...

## Security

- **API Key Authentication**: Set `API_KEY` in `.env` to enable authentication
- **CORS**: Configured to allow Flutter web apps (adjust `allow_origins` in `main.py` for production)
- **Input Validation**: All JSON is validated before saving

## Testing

Test the API using curl or any HTTP client:

```bash
# Health check
curl http://localhost:8000/health

# Get users
curl http://localhost:8000/pos_1234567890/users.json

# Save users
curl -X POST http://localhost:8000/pos_1234567890/users.json \
  -H "Content-Type: application/json" \
  -d '[{"id": "user1", "name": "Test User"}]'
```

## Integration with Flutter App

In your Flutter app settings, configure:
- **Database Source Type**: `api`
- **API Base URL**: `http://localhost:8000` (or your server URL)
- **App ID**: Your unique app ID (e.g., `pos_1234567890_abc123`)
- **API Key**: Your API key (if configured)

## Troubleshooting

### Port Already in Use
Change the port in `.env` file or use:
```bash
uvicorn main:app --port 8001
```

### Permission Errors
Ensure the `database` directory has write permissions:
```bash
chmod -R 755 database/
```

### CORS Issues
If you encounter CORS errors, check the `allow_origins` in `main.py` and ensure your Flutter web app's domain is included.

## License

Same as the main POS project.
