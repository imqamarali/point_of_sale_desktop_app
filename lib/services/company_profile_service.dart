import 'dart:io';
import '../models/company_profile.dart';
import 'activity_log_service.dart';
import 'user_management_service.dart';
import '../server/database_file_service.dart';
import '../utils/app_paths.dart';

class CompanyProfileService {
  static CompanyProfile? _companyProfile;
  static bool _initialized = false;
  static const String _companyProfileFileName = 'company_profile.json';
  static const String _imagesFolder = 'assets/images/company';

  // Get the images directory
  static Future<Directory> _getImagesDirectory() async {
    final currentDir = AppPaths.root;
    final imagesDir = Directory('${currentDir.path}/$_imagesFolder');
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  // Load company profile from file or API using DatabaseFileService
  static Future<CompanyProfile?> _loadCompanyProfileFromFile() async {
    return await DatabaseFileService.loadJsonObject<CompanyProfile>(
      _companyProfileFileName,
      (json) => CompanyProfile.fromJson(json),
    );
  }

  // Save company profile to file or API using DatabaseFileService
  static Future<void> _saveCompanyProfileToFile() async {
    if (_companyProfile != null) {
      await DatabaseFileService.saveJsonObject<CompanyProfile>(
        _companyProfileFileName,
        _companyProfile!,
        (profile) => profile.toJson(),
      );
    }
  }

  // Refresh company profile from server/files
  static Future<void> refreshFromFiles() async {
    final loadedProfile = await _loadCompanyProfileFromFile();
    if (loadedProfile != null) {
      _companyProfile = loadedProfile;
      _initialized = true;
    }
  }

  // Copy image file to assets/images/company folder
  static Future<String?> _copyImageFile(
      String sourcePath, String fileName) async {
    try {
      final sourceFile = File(sourcePath);
      if (!await sourceFile.exists()) {
        throw Exception('Source file does not exist: $sourcePath');
      }

      // Get or create the images directory
      final imagesDir = await _getImagesDirectory();

      // Ensure directory exists
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }

      final targetFile = File('${imagesDir.path}/$fileName');

      // Delete existing file with same name if it exists
      if (await targetFile.exists()) {
        await targetFile.delete();
      }

      // Copy the file
      await sourceFile.copy(targetFile.path);

      // Verify the file was copied successfully
      if (!await targetFile.exists()) {
        throw Exception(
            'File copy failed - target file does not exist after copy');
      }

      // Return relative path for storage (relative to project root)
      // This path will be saved in the profile JSON
      final relativePath = '$_imagesFolder/$fileName';
      print('Logo file saved to: ${targetFile.path}');
      print('Relative path saved in profile: $relativePath');
      return relativePath;
    } catch (e, stackTrace) {
      print('Error copying image file: $e');
      print('Stack trace: $stackTrace');
      throw Exception('Failed to copy image file: $e');
    }
  }

  // Initialize company profile
  static Future<void> initialize() async {
    if (_initialized) return;

    // Always refresh from files/API first
    await refreshFromFiles();

    _initialized = true;
  }

  static void initializeSync() {
    // This is a no-op if already initialized
  }

  // Get company profile
  static CompanyProfile? getCompanyProfile() {
    if (!_initialized) {
      initializeSync();
    }
    return _companyProfile;
  }

  // Update company profile
  static Future<CompanyProfile> updateCompanyProfile(
    CompanyProfile profile, {
    String? userId,
  }) async {
    await initialize();

    final updatedProfile = profile.copyWith(
      updatedAt: DateTime.now(),
    );

    _companyProfile = updatedProfile;
    await _saveCompanyProfileToFile();

    // Log activity
    if (userId != null) {
      final currentUser = UserManagementService.getUserById(userId);
      await ActivityLogService.log(
        userId: userId,
        userName: currentUser?.fullName ?? currentUser?.username,
        module: 'Settings',
        action: 'Updated',
        entityType: 'Company Profile',
        entityId: updatedProfile.id,
        entityName: updatedProfile.name,
        details: 'Updated company profile information',
      );
    }

    return updatedProfile;
  }

  // Update company logo
  static Future<String?> updateCompanyLogo(
    String imagePath, {
    String? userId,
  }) async {
    await initialize();

    if (_companyProfile == null) {
      throw Exception('Company profile not initialized');
    }

    try {
      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = imagePath.split('.').last;
      final fileName = 'logo_$timestamp.$extension';

      // Copy image to assets/images/company folder
      final savedPath = await _copyImageFile(imagePath, fileName);

      if (savedPath != null) {
        // Ensure path doesn't have leading slash
        final cleanPath =
            savedPath.startsWith('/') ? savedPath.substring(1) : savedPath;

        // Update profile with new logo path
        _companyProfile = _companyProfile!.copyWith(
          logoPath: cleanPath,
          updatedAt: DateTime.now(),
        );

        // Save the updated profile to file/API
        await _saveCompanyProfileToFile();

        // Log activity
        if (userId != null) {
          final currentUser = UserManagementService.getUserById(userId);
          await ActivityLogService.log(
            userId: userId,
            userName: currentUser?.fullName ?? currentUser?.username,
            module: 'Settings',
            action: 'Updated',
            entityType: 'Company Profile',
            entityId: _companyProfile!.id,
            entityName: _companyProfile!.name,
            details: 'Updated company logo',
          );
        }

        return savedPath;
      }
    } catch (e) {
      throw Exception('Failed to update company logo: $e');
    }

    return null;
  }

  // Update company image
  static Future<String?> updateCompanyImage(
    String imagePath, {
    String? userId,
  }) async {
    await initialize();

    if (_companyProfile == null) {
      throw Exception('Company profile not initialized');
    }

    try {
      // Generate unique filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = imagePath.split('.').last;
      final fileName = 'image_$timestamp.$extension';

      // Copy image to assets folder
      final savedPath = await _copyImageFile(imagePath, fileName);

      if (savedPath != null) {
        // Delete old image if exists
        if (_companyProfile!.imagePath != null) {
          try {
            final oldFile =
                File('${AppPaths.root.path}/${_companyProfile!.imagePath}');
            if (await oldFile.exists()) {
              await oldFile.delete();
            }
          } catch (e) {
            // Ignore errors when deleting old file
          }
        }

        // Update profile with new image path
        _companyProfile = _companyProfile!.copyWith(
          imagePath: savedPath,
          updatedAt: DateTime.now(),
        );
        await _saveCompanyProfileToFile();

        // Log activity
        if (userId != null) {
          final currentUser = UserManagementService.getUserById(userId);
          await ActivityLogService.log(
            userId: userId,
            userName: currentUser?.fullName ?? currentUser?.username,
            module: 'Settings',
            action: 'Updated',
            entityType: 'Company Profile',
            entityId: _companyProfile!.id,
            entityName: _companyProfile!.name,
            details: 'Updated company image',
          );
        }

        return savedPath;
      }
    } catch (e) {
      throw Exception('Failed to update company image: $e');
    }

    return null;
  }
}
