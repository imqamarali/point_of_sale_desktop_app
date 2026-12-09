# Configure Flutter App to Use API

## Automatic Configuration ✅

The Flutter app will **automatically configure itself** to use the API server on startup if:
- API is not already configured, OR
- Database source type is not set to 'api'

**Default settings:**
- API Base URL: `http://localhost:8000`
- Database Source Type: `api`
- App ID: Auto-generated (preserved if exists)

## Manual Configuration (Optional)

If you want to configure manually or change settings:

### Method 1: Through UI
1. Open the Flutter app
2. Go to **Settings > Admin Area**
3. Click the **Database Configuration** button (gear icon)
4. Set:
   - **Database Source Type**: `api`
   - **API Base URL**: `http://localhost:8000`
   - **App ID**: Your app ID (or leave to auto-generate)
   - **API Key**: Leave empty (unless you configured one in `.env`)
5. Click **Test Connection** to verify
6. Click **Save**

### Method 2: Programmatically
```dart
import 'package:point_of_sale/utils/api_config_helper.dart';

// Configure API
await ApiConfigHelper.configureApi(
  apiBaseUrl: 'http://localhost:8000',
  appId: 'your-app-id', // Optional
  apiKey: null, // Optional
);

// Or quick setup with defaults
await ApiConfigHelper.quickSetupLocalhost();
```

## Verify Configuration

After the app starts, check the console/debug output:
```
✅ Auto-configured API settings
   API Base URL: http://localhost:8000
   App ID: pos_1234567890_abc123
```

## Testing the Connection

1. **Start the API server** (if not already running):
   ```bash
   cd apis
   python main.py
   ```

2. **Start/Restart the Flutter app**

3. **Check the app** - it should now:
   - Load data from the API
   - Save data to the API
   - Work on all platforms (Windows, Web, Mobile)

## Troubleshooting

### App still using local files
- Restart the Flutter app completely
- Check console for auto-configuration message
- Verify API server is running on port 8000

### Connection errors
- Ensure API server is running: `http://localhost:8000`
- Check firewall isn't blocking port 8000
- Verify API Base URL in settings matches server URL

### Data not loading
- Check API server logs for errors
- Verify app ID matches between Flutter and API
- Ensure data exists in `apis/database/{app_id}/`

## Next Steps

1. ✅ API server is running
2. ✅ Flutter app auto-configured
3. ✅ Test login and data operations
4. ✅ Verify data is saving/loading from API

Your POS system is now fully API-powered! 🎉
