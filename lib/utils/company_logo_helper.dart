import 'dart:io';
import 'package:pdf/widgets.dart' as pw;
import '../services/company_profile_service.dart';
import 'app_paths.dart';

class CompanyLogoHelper {
  /// Get company logo as PDF image widget
  /// Returns company logo if available, otherwise returns Flutter logo as fallback
  static Future<pw.Widget> getCompanyLogoPdfWidget({
    double width = 58,
    double height = 58,
  }) async {
    try {
      // Always refresh from files/API to get latest logo
      await CompanyProfileService.refreshFromFiles();
      await CompanyProfileService.initialize();
      final profile = CompanyProfileService.getCompanyProfile();

      if (profile?.logoPath != null && profile!.logoPath!.isNotEmpty) {
        final logoFile = await _getLogoFile(profile.logoPath!);
        if (logoFile != null && await logoFile.exists()) {
          try {
            final imageBytes = await logoFile.readAsBytes();
            final image = pw.MemoryImage(imageBytes);
            return pw.SizedBox(
              width: width,
              height: height,
              child: pw.Image(image, fit: pw.BoxFit.contain),
            );
          } catch (e) {
            // If image loading fails, fallback to Flutter logo
            return pw.SizedBox(
                width: width, height: height, child: pw.FlutterLogo());
          }
        }
      }
    } catch (e) {
      // If any error occurs, fallback to Flutter logo
    }

    // Fallback to Flutter logo
    return pw.SizedBox(width: width, height: height, child: pw.FlutterLogo());
  }

  /// Get company logo file from path
  static Future<File?> _getLogoFile(String path) async {
    try {
      // Path is stored as 'assets/images/company/logo_xxx.png'
      // Clean the path (remove leading slash if present)
      String cleanPath = path.startsWith('/') ? path.substring(1) : path;

      // 1. Try relative path from project root (most common)
      var file = File('${AppPaths.root.path}/$cleanPath');
      if (await file.exists()) {
        return file;
      }

      // 2. Try just the filename in the expected directory
      final fileName = cleanPath.split('/').last;
      file = File('${AppPaths.root.path}/assets/images/company/$fileName');
      if (await file.exists()) {
        return file;
      }
    } catch (e) {
      // Ignore errors
    }
    return null;
  }

  /// Get company logo file path for UI widgets
  static Future<File?> getCompanyLogoFile() async {
    try {
      // Always refresh from files/API to get latest logo
      await CompanyProfileService.refreshFromFiles();
      await CompanyProfileService.initialize();
      final profile = CompanyProfileService.getCompanyProfile();

      if (profile?.logoPath != null && profile!.logoPath!.isNotEmpty) {
        return await _getLogoFile(profile.logoPath!);
      }
    } catch (e) {
      // Ignore errors
    }
    return null;
  }
}
