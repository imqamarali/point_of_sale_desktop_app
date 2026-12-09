import 'dart:convert';
import 'dart:io';
import '../models/app_settings.dart';

/// API Client for database operations
/// Handles all HTTP requests to the database API
class DatabaseApiClient {
  static HttpClient? _httpClient;

  /// Get HTTP client (reused)
  static HttpClient _getHttpClient() {
    _httpClient ??= HttpClient();
    return _httpClient!;
  }

  /// Get API endpoint URL for a file
  /// Structure: {baseUrl}/{appId}/{filename}
  static String _getApiUrl(AppSettings settings, String fileName) {
    if (settings.databaseApiBaseUrl == null ||
        settings.databaseApiBaseUrl!.isEmpty) {
      throw Exception('API base URL is not configured');
    }

    if (settings.appId.isEmpty) {
      throw Exception('App ID is not configured');
    }

    String baseUrl = settings.databaseApiBaseUrl!.endsWith('/')
        ? settings.databaseApiBaseUrl!
            .substring(0, settings.databaseApiBaseUrl!.length - 1)
        : settings.databaseApiBaseUrl!;

    // Structure: {baseUrl}/{appId}/{filename}
    return '$baseUrl/${settings.appId}/$fileName';
  }

  /// Add common headers to request
  static void _addHeaders(HttpClientRequest request, AppSettings settings) {
    // Add API key header if configured
    if (settings.databaseApiKey != null &&
        settings.databaseApiKey!.isNotEmpty) {
      request.headers.add('X-API-Key', settings.databaseApiKey!);
    }
    request.headers.add('Content-Type', 'application/json');
  }

  /// Load JSON array from API endpoint
  static Future<List<T>> loadJsonArray<T>(
    AppSettings settings,
    String fileName,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final apiUrl = _getApiUrl(settings, fileName);
      final client = _getHttpClient();
      final uri = Uri.parse(apiUrl);

      final request = await client.getUrl(uri);
      _addHeaders(request, settings);

      final response = await request.close();

      if (response.statusCode == 200) {
        final responseBody = await response.transform(utf8.decoder).join();
        if (responseBody.trim().isEmpty) {
          return [];
        }
        final jsonData = json.decode(responseBody) as List;
        return jsonData
            .map((json) => fromJson(json as Map<String, dynamic>))
            .toList();
      } else {
        print('API GET error for $fileName: Status ${response.statusCode}');
      }
    } catch (e) {
      print('Error loading JSON array from API: $e');
    }
    return [];
  }

  /// Load JSON object from API endpoint
  static Future<T?> loadJsonObject<T>(
    AppSettings settings,
    String fileName,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    try {
      final apiUrl = _getApiUrl(settings, fileName);
      final client = _getHttpClient();
      final uri = Uri.parse(apiUrl);

      final request = await client.getUrl(uri);
      _addHeaders(request, settings);

      final response = await request.close();

      if (response.statusCode == 200) {
        final responseBody = await response.transform(utf8.decoder).join();
        if (responseBody.trim().isEmpty) {
          return null;
        }
        final jsonData = json.decode(responseBody) as Map<String, dynamic>;
        return fromJson(jsonData);
      } else {
        print('API GET error for $fileName: Status ${response.statusCode}');
      }
    } catch (e) {
      print('Error loading JSON object from API: $e');
    }
    return null;
  }

  /// Save JSON array to API endpoint (POST/PUT request)
  static Future<bool> saveJsonArray<T>(
    AppSettings settings,
    String fileName,
    List<T> data,
    Map<String, dynamic> Function(T) toJson,
  ) async {
    try {
      final apiUrl = _getApiUrl(settings, fileName);
      final client = _getHttpClient();
      final uri = Uri.parse(apiUrl);

      final jsonData = json.encode(data.map((item) => toJson(item)).toList());

      // Try PUT first (most common for updates)
      try {
        final putRequest = await client.putUrl(uri);
        _addHeaders(putRequest, settings);
        putRequest.write(jsonData);

        final putResponse = await putRequest.close();

        if (putResponse.statusCode >= 200 && putResponse.statusCode < 300) {
          return true;
        } else if (putResponse.statusCode == 501) {
          // Server doesn't support PUT, will try POST below
          await putResponse.drain();
          print('API PUT not implemented (501) for $fileName, trying POST...');
        } else {
          final responseBody = await putResponse.transform(utf8.decoder).join();
          print(
              'API PUT save error for $fileName: Status ${putResponse.statusCode}');
          print('Response: $responseBody');
        }
      } catch (e) {
        print('Error with PUT request: $e');
      }

      // If PUT didn't work, try POST as fallback
      try {
        final postRequest = await client.postUrl(uri);
        _addHeaders(postRequest, settings);
        postRequest.write(jsonData);

        final postResponse = await postRequest.close();

        if (postResponse.statusCode >= 200 && postResponse.statusCode < 300) {
          return true;
        } else {
          final responseBody =
              await postResponse.transform(utf8.decoder).join();
          print(
              'API POST save error for $fileName: Status ${postResponse.statusCode}');
          print('Response: $responseBody');
        }
      } catch (e) {
        print('Error with POST request: $e');
      }
    } catch (e) {
      print('Error saving JSON array to API: $e');
    }
    return false;
  }

  /// Save JSON object to API endpoint (POST/PUT request)
  static Future<bool> saveJsonObject<T>(
    AppSettings settings,
    String fileName,
    T data,
    Map<String, dynamic> Function(T) toJson,
  ) async {
    try {
      final apiUrl = _getApiUrl(settings, fileName);
      final client = _getHttpClient();
      final uri = Uri.parse(apiUrl);

      final jsonData = json.encode(toJson(data));

      // Try POST first (most common for create/update)
      try {
        final postRequest = await client.postUrl(uri);
        _addHeaders(postRequest, settings);
        postRequest.write(jsonData);

        final postResponse = await postRequest.close();

        if (postResponse.statusCode >= 200 && postResponse.statusCode < 300) {
          return true;
        } else if (postResponse.statusCode == 501) {
          // Server doesn't support POST, will try PUT below
          await postResponse.drain();
          print('API POST not implemented (501) for $fileName, trying PUT...');
        } else {
          final responseBody =
              await postResponse.transform(utf8.decoder).join();
          print(
              'API POST save error for $fileName: Status ${postResponse.statusCode}');
          print('Response: $responseBody');
        }
      } catch (e) {
        print('Error with POST request: $e');
      }

      // If POST didn't work, try PUT as fallback
      try {
        final putRequest = await client.putUrl(uri);
        _addHeaders(putRequest, settings);
        putRequest.write(jsonData);

        final putResponse = await putRequest.close();

        if (putResponse.statusCode >= 200 && putResponse.statusCode < 300) {
          return true;
        } else {
          final responseBody = await putResponse.transform(utf8.decoder).join();
          print(
              'API PUT save error for $fileName: Status ${putResponse.statusCode}');
          print('Response: $responseBody');
        }
      } catch (e) {
        print('Error with PUT request: $e');
      }
    } catch (e) {
      print('Error saving JSON object to API: $e');
    }
    return false;
  }

  /// Test API connection by checking if required files exist
  /// Returns a map with 'success' boolean and 'message' string
  static Future<Map<String, dynamic>> testConnection({
    required String apiBaseUrl,
    required String appId,
    String? apiKey,
  }) async {
    try {
      // Required database files for basic functionality
      final requiredFiles = [
        'settings.json',
        'users.json',
        'roles.json',
        'permissions.json',
      ];

      // Optional but recommended files
      final recommendedFiles = [
        'activity_logs.json',
        'products.json',
        'categories.json',
        'warehouses.json',
        'customers.json',
        'customer_groups.json',
        'accounts.json',
        'account_groups.json',
        'account_categories.json',
        'taxes.json',
        'payment_methods.json',
        'company_profile.json',
      ];

      String baseUrl = apiBaseUrl.endsWith('/')
          ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
          : apiBaseUrl;

      final client = _getHttpClient();
      final missingRequiredFiles = <String>[];
      final missingRecommendedFiles = <String>[];

      // Test each required file
      for (final fileName in requiredFiles) {
        try {
          final url = '$baseUrl/$appId/$fileName';
          final uri = Uri.parse(url);
          final request = await client.getUrl(uri);

          // Add API key header if provided
          if (apiKey != null && apiKey.isNotEmpty) {
            request.headers.add('X-API-Key', apiKey);
          }
          request.headers.add('Content-Type', 'application/json');

          final response = await request.close();

          if (response.statusCode != 200) {
            missingRequiredFiles.add(fileName);
          }
        } catch (e) {
          missingRequiredFiles.add(fileName);
        }
      }

      // If required files are missing, return error immediately
      if (missingRequiredFiles.isNotEmpty) {
        return {
          'success': false,
          'message':
              'Connection failed. Missing required files: ${missingRequiredFiles.join(", ")}',
          'missingRequiredFiles': missingRequiredFiles,
        };
      }

      // Check recommended files (optional, just for information)
      for (final fileName in recommendedFiles) {
        try {
          final url = '$baseUrl/$appId/$fileName';
          final uri = Uri.parse(url);
          final request = await client.getUrl(uri);

          if (apiKey != null && apiKey.isNotEmpty) {
            request.headers.add('X-API-Key', apiKey);
          }
          request.headers.add('Content-Type', 'application/json');

          final response = await request.close();

          if (response.statusCode != 200) {
            missingRecommendedFiles.add(fileName);
          }
        } catch (e) {
          // Recommended files missing is not critical
          missingRecommendedFiles.add(fileName);
        }
      }

      // Connection successful - all required files exist
      String message =
          'Connection successful! All required files are accessible.';
      if (missingRecommendedFiles.isNotEmpty) {
        message +=
            '\nNote: Some optional files are missing (${missingRecommendedFiles.length} files).';
      }

      return {
        'success': true,
        'message': message,
        'missingRecommendedFiles': missingRecommendedFiles,
      };
    } catch (e) {
      return {
        'success': false,
        'message': 'Connection failed: $e',
      };
    }
  }
}
