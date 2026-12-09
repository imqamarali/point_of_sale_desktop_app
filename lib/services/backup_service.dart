import 'dart:convert';
import 'dart:io';
import '../utils/app_paths.dart';

class BackupService {
  static const String _databaseFolder = 'database';
  static const String _backupsFolder = 'backups';

  // Get the database directory
  static Future<Directory> _getDatabaseDirectory() async {
    final currentDir = AppPaths.root;
    final databaseDir = Directory('${currentDir.path}/lib/$_databaseFolder');
    if (!await databaseDir.exists()) {
      await databaseDir.create(recursive: true);
    }
    return databaseDir;
  }

  // Get the backups directory
  static Future<Directory> _getBackupsDirectory() async {
    final currentDir = AppPaths.root;
    final backupsDir = Directory('${currentDir.path}/lib/$_backupsFolder');
    if (!await backupsDir.exists()) {
      await backupsDir.create(recursive: true);
    }
    return backupsDir;
  }

  // Create a backup
  static Future<Map<String, dynamic>> createBackup() async {
    try {
      final dbDir = await _getDatabaseDirectory();
      final backupsDir = await _getBackupsDirectory();

      // Generate backup name with timestamp
      final now = DateTime.now();
      final backupName =
          'Backup_${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}_${now.hour.toString().padLeft(2, '0')}-${now.minute.toString().padLeft(2, '0')}-${now.second.toString().padLeft(2, '0')}';
      final backupDir = Directory('${backupsDir.path}/$backupName');

      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }

      // Get all JSON files from database directory
      final databaseFiles = await dbDir.list().toList();
      int totalSize = 0;
      int filesCount = 0;

      for (final entity in databaseFiles) {
        if (entity is File && entity.path.endsWith('.json')) {
          final fileName = entity.path.split(Platform.pathSeparator).last;
          final backupFile = File('${backupDir.path}/$fileName');

          // Copy file
          final content = await entity.readAsBytes();
          await backupFile.writeAsBytes(content);

          totalSize += content.length;
          filesCount++;
        }
      }

      // Create backup metadata
      final metadata = {
        'id': 'BK_${now.millisecondsSinceEpoch}',
        'name': backupName,
        'date': now.toIso8601String(),
        'size': _formatBytes(totalSize),
        'status': 'Completed',
        'filesCount': filesCount,
        'path': backupDir.path,
      };

      final metadataFile = File('${backupDir.path}/backup_metadata.json');
      await metadataFile.writeAsString(json.encode(metadata));

      return metadata;
    } catch (e) {
      rethrow;
    }
  }

  // List all backups
  static Future<List<Map<String, dynamic>>> listBackups() async {
    try {
      final backupsDir = await _getBackupsDirectory();

      if (!await backupsDir.exists()) {
        return [];
      }

      final backupDirs = await backupsDir.list().toList();
      final backups = <Map<String, dynamic>>[];

      for (final entity in backupDirs) {
        if (entity is Directory) {
          final metadataFile = File('${entity.path}/backup_metadata.json');

          if (await metadataFile.exists()) {
            try {
              final content = await metadataFile.readAsString();
              final metadata = json.decode(content) as Map<String, dynamic>;
              backups.add(metadata);
            } catch (e) {
              // Skip corrupted metadata files
            }
          } else {
            // Fallback: create metadata from directory name
            final dirName = entity.path.split(Platform.pathSeparator).last;
            if (dirName.startsWith('Backup_')) {
              final dirStat = await entity.stat();
              backups.add({
                'id': 'BK_${dirName.hashCode}',
                'name': dirName,
                'date': dirStat.modified.toIso8601String(),
                'size': _calculateDirectorySize(entity).toString(),
                'status': 'Completed',
                'path': entity.path,
              });
            }
          }
        }
      }

      // Sort by date (newest first)
      backups.sort((a, b) {
        final dateA = DateTime.parse(a['date'] as String);
        final dateB = DateTime.parse(b['date'] as String);
        return dateB.compareTo(dateA);
      });

      return backups;
    } catch (e) {
      return [];
    }
  }

  // Restore from a backup
  static Future<void> restoreBackup(String backupId) async {
    try {
      final backupsDir = await _getBackupsDirectory();
      final dbDir = await _getDatabaseDirectory();

      // Find backup directory
      Directory? foundBackupDir;
      final backupDirs = await backupsDir.list().toList();

      for (final entity in backupDirs) {
        if (entity is Directory) {
          final metadataFile = File('${entity.path}/backup_metadata.json');
          if (await metadataFile.exists()) {
            final content = await metadataFile.readAsString();
            final metadata = json.decode(content) as Map<String, dynamic>;
            if (metadata['id'] == backupId) {
              foundBackupDir = entity;
              break;
            }
          } else {
            // Fallback: check if ID matches hash
            final dirName = entity.path.split(Platform.pathSeparator).last;
            if (dirName.startsWith('Backup_') &&
                'BK_${dirName.hashCode}' == backupId) {
              foundBackupDir = entity;
              break;
            }
          }
        }
      }

      if (foundBackupDir == null) {
        throw Exception('Backup not found');
      }

      // Copy all JSON files from backup to database directory
      final backupFiles = await foundBackupDir.list().toList();

      for (final entity in backupFiles) {
        if (entity is File && entity.path.endsWith('.json')) {
          final fileName = entity.path.split(Platform.pathSeparator).last;

          // Skip backup metadata file
          if (fileName == 'backup_metadata.json') {
            continue;
          }

          final targetFile = File('${dbDir.path}/$fileName');
          final content = await entity.readAsBytes();
          await targetFile.writeAsBytes(content);
        }
      }
    } catch (e) {
      rethrow;
    }
  }

  // Delete a backup
  static Future<void> deleteBackup(String backupId) async {
    try {
      final backupsDir = await _getBackupsDirectory();
      final backupDirs = await backupsDir.list().toList();

      for (final entity in backupDirs) {
        if (entity is Directory) {
          final metadataFile = File('${entity.path}/backup_metadata.json');
          if (await metadataFile.exists()) {
            final content = await metadataFile.readAsString();
            final metadata = json.decode(content) as Map<String, dynamic>;
            if (metadata['id'] == backupId) {
              await entity.delete(recursive: true);
              return;
            }
          } else {
            // Fallback: check if ID matches hash
            final dirName = entity.path.split(Platform.pathSeparator).last;
            if (dirName.startsWith('Backup_') &&
                'BK_${dirName.hashCode}' == backupId) {
              await entity.delete(recursive: true);
              return;
            }
          }
        }
      }

      throw Exception('Backup not found');
    } catch (e) {
      rethrow;
    }
  }

  // Helper: Format bytes to human readable size
  static String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(2)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  // Helper: Calculate directory size
  static Future<int> _calculateDirectorySize(Directory dir) async {
    int size = 0;
    try {
      final entities = await dir.list(recursive: true).toList();
      for (final entity in entities) {
        if (entity is File) {
          size += await entity.length();
        }
      }
    } catch (e) {
      // Ignore errors
    }
    return size;
  }
}
