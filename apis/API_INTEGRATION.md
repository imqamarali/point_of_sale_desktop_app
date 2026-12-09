# Flutter App Integration Guide

## Overview

This guide explains how to integrate the Python API server with your Flutter POS application.

## API Server Structure

The API follows this URL structure:
```
{baseUrl}/{appId}/{filename}
```

Example:
```
http://localhost:8000/pos_1234567890_abc123/users.json
```

## Flutter App Configuration

### Step 1: Start the API Server

1. Navigate to the `apis` folder
2. Run `start.bat` (Windows) or `./start.sh` (Linux/Mac)
3. Server will start on `http://localhost:8000`

### Step 2: Configure Flutter App Settings

In your Flutter app, go to **Settings > Database Configuration** and set:

- **Database Source Type**: `api`
- **API Base URL**: `http://localhost:8000` (or your server URL)
- **App ID**: Your unique app ID (e.g., `pos_1234567890_abc123`)
- **API Key**: Leave empty if you didn't configure one in `.env`

### Step 3: Migrate Existing Data (Optional)

If you have existing data in `lib/database/`, migrate it:

```bash
cd apis
python migrate_data.py YOUR_APP_ID
```

This will copy all JSON files to `apis/database/YOUR_APP_ID/`

## API Endpoints Reference

### GET - Load Data
```
GET /{app_id}/{filename}
Headers:
  X-API-Key: your-api-key (optional)
```

**Response:**
- `200 OK`: Returns JSON array `[]` or object `{}`
- `401 Unauthorized`: Invalid API key
- `404 Not Found`: File doesn't exist (returns empty array `[]`)

### POST/PUT - Save Data
```
POST /{app_id}/{filename}
PUT /{app_id}/{filename}
Headers:
  X-API-Key: your-api-key (optional)
  Content-Type: application/json
Body: JSON array or object
```

**Response:**
- `200 OK`: Success message
- `401 Unauthorized`: Invalid API key
- `500 Internal Server Error`: Server error

## Supported Files

All JSON files used by the POS system are supported:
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

## Testing the Integration

1. **Start the API server**
2. **Configure Flutter app** with API settings
3. **Test in Flutter app:**
   - Try logging in (should load users from API)
   - Create a product (should save to API)
   - View products (should load from API)

## Troubleshooting

### Connection Refused
- Ensure the API server is running
- Check the API Base URL in Flutter settings
- Verify firewall isn't blocking port 8000

### 401 Unauthorized
- Check if API key is configured in `.env`
- Verify API key matches in Flutter settings
- If API key is empty in `.env`, leave it empty in Flutter

### Data Not Loading
- Check API server logs for errors
- Verify app ID matches between Flutter and API
- Ensure files exist in `apis/database/{app_id}/`

### CORS Errors (Web)
- The API is configured to allow all origins (`*`)
- For production, update `allow_origins` in `main.py`

## Production Deployment

### Security Recommendations

1. **Set API Key:**
   ```env
   API_KEY=your-secure-random-key-here
   ```

2. **Update CORS:**
   ```python
   # In main.py
   allow_origins=["https://yourdomain.com"]
   ```

3. **Use HTTPS:**
   - Set up SSL certificate
   - Update API Base URL to `https://`

4. **Environment Variables:**
   - Never commit `.env` file
   - Use secure secret management in production

### Deployment Options

1. **Docker** (recommended)
2. **Cloud platforms** (AWS, Google Cloud, Azure)
3. **VPS** with nginx reverse proxy
4. **Heroku/Railway** for quick deployment

## API Client Code

The Flutter app uses `lib/server/api_client.dart` which automatically:
- Handles GET requests for loading data
- Handles POST/PUT requests for saving data
- Adds API key headers
- Handles errors gracefully

No changes needed to Flutter code - just configure the settings!

## Support

For issues or questions:
1. Check API server logs
2. Verify Flutter app settings
3. Test API endpoints with `test_api.py`
4. Check `README.md` for detailed documentation
