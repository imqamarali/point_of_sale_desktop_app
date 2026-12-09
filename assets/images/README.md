# POS System Logo Assets

This folder contains the logo and icon assets for the Point of Sale system.

## Files

- **logo.svg** - Full logo with shopping cart, POS terminal, and "POS" text. Best for headers and branding.
- **app_icon.svg** - App icon version optimized for mobile/desktop app icons (512x512 viewBox).
- **logo_simple.svg** - Simplified logo version for smaller spaces (150x150).

## Usage in Flutter

### Using SVG logos:

```dart
import 'package:flutter_svg/flutter_svg.dart';

// Full logo
SvgPicture.asset(
  'assets/images/logo.svg',
  width: 200,
  height: 200,
)

// Simple logo
SvgPicture.asset(
  'assets/images/logo_simple.svg',
  width: 150,
  height: 150,
)
```

### Converting to PNG (for app icons):

To generate PNG app icons from the SVG:
1. Use tools like Figma, Inkscape, or online SVG to PNG converters
2. Generate sizes: 192x192, 512x512 for web
3. Generate iOS sizes: 1024x1024 (single size for App Store)
4. Generate Android sizes: Multiple sizes (mdpi, hdpi, xhdpi, xxhdpi, xxxhdpi)

### Color Scheme

- Primary: Indigo (#6366f1)
- Secondary: Purple (#8b5cf6)
- Accent: Green (#10b981) for success indicators
- Blue: (#3b82f6) for items

## Design Notes

The logo combines:
- A shopping cart representing retail/sales
- A POS terminal representing the system
- Modern gradient colors matching the dashboard theme
- Clean, professional design suitable for business use
