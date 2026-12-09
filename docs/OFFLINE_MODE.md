# Offline Mode - Local Files Support

## Overview

The POS system now supports **two database modes**:

1. **API Mode** - Data stored on remote server via API calls
2. **Local Files Mode** - Data stored in `lib/database/` folder (offline mode)

## Configuration

### Setting Database Mode

1. Go to **Settings > Admin Area**
2. Click **Database Configuration** (gear icon)
3. Select database source type:
   - **Local Files** - Uses `lib/database/` folder
   - **API Endpoint** - Uses remote API server

### Local Files Mode

**Path:** `lib/database/`

- **Reading:** Uses `rootBundle.loadString()` - works on all platforms (Windows, Web, Mobile)
- **Writing:** 
  - **Desktop/Mobile:** Writes directly to file system at `lib/database/`
  - **Web:** Cannot write to assets (read-only) - saves are skipped silently

**Default Path:** `lib/database/` (relative to project root)

**Custom Path:** Can be configured in Database Configuration dialog

### API Mode

**Configuration:**
- **API Base URL:** e.g., `http://localhost:8000`
- **App ID:** Unique identifier for your app instance
- **API Key:** Optional authentication key

## How It Works

### Reading Data

```dart
// Automatically uses correct source based on settings
final users = await DatabaseFileService.loadJsonArray<User>(
  'users.json',
  (json) => User.fromJson(json),
);
```

**Local Mode:**
- Reads from `lib/database/users.json` using `rootBundle.loadString()`
- Works on all platforms (Windows, Web, Mobile)

**API Mode:**
- Makes GET request to `{apiBaseUrl}/{appId}/users.json`
- Requires API server to be running

### Writing Data

```dart
// Automatically uses correct source based on settings
await DatabaseFileService.saveJsonArray<User>(
  'users.json',
  users,
  (user) => user.toJson(),
);
```

**Local Mode:**
- **Desktop/Mobile:** Writes to `lib/database/users.json` on file system
- **Web:** Skips save (assets are read-only)

**API Mode:**
- Makes POST/PUT request to `{apiBaseUrl}/{appId}/users.json`
- Requires API server to be running

## File Structure

```
point_of_sale/
├── lib/
│   └── database/          # Local files mode storage
│       ├── users.json
│       ├── products.json
│       ├── sales_invoices.json
│       └── ...
├── apis/                  # API server (for API mode)
│   └── database/
│       └── {app_id}/
│           ├── users.json
│           └── ...
└── pubspec.yaml           # Includes lib/database/ as asset
```

## Switching Between Modes

1. **From Local to API:**
   - Set Database Source Type to "API Endpoint"
   - Configure API Base URL and App ID
   - Test connection
   - Save settings
   - Data will now be read/written via API

2. **From API to Local:**
   - Set Database Source Type to "Local Files"
   - Optionally set custom local path
   - Save settings
   - Data will now be read/written to `lib/database/`

**Note:** When switching modes, existing data in one mode won't automatically migrate to the other. You may need to manually copy data or use the migration script.

## Platform Support

### Windows/Mobile (Desktop)
- ✅ **Local Mode:** Full read/write support
- ✅ **API Mode:** Full read/write support

### Web
- ✅ **Local Mode:** Read-only (can read from assets, cannot write)
- ✅ **API Mode:** Full read/write support (recommended for web)

## Best Practices

1. **Web Platform:** Use API mode for full functionality
2. **Desktop/Mobile:** Use Local Files mode for offline operation
3. **Development:** Use Local Files mode for faster iteration
4. **Production:** Use API mode for centralized data management

## Troubleshooting

### Local Files Not Found
- Ensure `lib/database/` is listed in `pubspec.yaml` assets
- Run `flutter pub get` to refresh assets
- For web, rebuild the app to bundle assets

### Cannot Write on Web
- This is expected - web assets are read-only
- Switch to API mode for write support on web
- Or use desktop/mobile for local file writes

### Data Not Syncing
- Check database source type in settings
- Verify API server is running (for API mode)
- Check file permissions (for local mode on desktop)

## Migration

### From Local to API

1. Start API server
2. Use migration script:
   ```bash
   cd apis
   python migrate_data.py YOUR_APP_ID
   ```
3. Configure app to use API mode
4. Test connection

### From API to Local

1. Export data from API (if needed)
2. Copy files to `lib/database/`
3. Configure app to use Local Files mode
4. Restart app

## Technical Details

### Implementation

The `DatabaseFileService` class automatically:
- Checks `settings.databaseSourceType`
- Routes to appropriate implementation:
  - `'api'` → `DatabaseApiClient`
  - `'local'` → File system / `rootBundle`

### Cache Management

Settings cache is cleared when:
- Database configuration is changed
- App settings are updated

This ensures the new database source is used immediately.
