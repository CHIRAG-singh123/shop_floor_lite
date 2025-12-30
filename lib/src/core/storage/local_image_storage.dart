import 'dart:io' if (dart.library.html) '../storage/local_image_storage_stub.dart' as io;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:uuid/uuid.dart';

/// Service for managing local image storage with fallback mechanisms.
/// 
/// Handles saving images to local storage when compression fails or
/// when we need to store images for offline access.
class LocalImageStorage {
  static const _uuid = Uuid();
  
  /// Gets the base directory for storing images
  /// Returns null on web (images stored in Firebase Storage on web)
  static Future<io.Directory?> _getImageDirectory(String subfolder) async {
    if (kIsWeb) {
      // Web doesn't support file system access
      return null;
    }
    final appDir = await getApplicationDocumentsDirectory();
    final imageDir = io.Directory(path.join(appDir.path, 'images', subfolder));
    
    if (!await imageDir.exists()) {
      await imageDir.create(recursive: true);
    }
    
    return imageDir;
  }
  
  /// Saves an image file to local storage
  /// Returns the relative path that can be stored in the database
  /// On web, returns null (images should be stored in Firebase Storage)
  static Future<String?> saveImage(io.File imageFile, String eventId) async {
    if (kIsWeb) {
      // Web doesn't support local file storage
      return null;
    }
    try {
      if (!await imageFile.exists()) {
        throw Exception('Source image file does not exist');
      }
      
      final imageDir = await _getImageDirectory('downtime');
      if (imageDir == null) return null;
      
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${eventId}_$timestamp.jpg';
      final targetPath = path.join(imageDir.path, fileName);
      
      // Copy the file to our storage directory
      final targetFile = await imageFile.copy(targetPath);
      
      // Return relative path for storage in database
      return path.join('images', 'downtime', fileName);
    } catch (e) {
      print('Error saving image to local storage: $e');
      return null;
    }
  }
  
  /// Saves image bytes to local storage
  /// On web, returns null (images should be stored in Firebase Storage)
  static Future<String?> saveImageBytes(Uint8List imageBytes, String eventId) async {
    if (kIsWeb) {
      // Web doesn't support local file storage
      return null;
    }
    try {
      final imageDir = await _getImageDirectory('downtime');
      if (imageDir == null) return null;
      
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${eventId}_$timestamp.jpg';
      final targetPath = path.join(imageDir.path, fileName);
      
      final targetFile = io.File(targetPath);
      await targetFile.writeAsBytes(imageBytes);
      
      // Return relative path for storage in database
      return path.join('images', 'downtime', fileName);
    } catch (e) {
      print('Error saving image bytes to local storage: $e');
      return null;
    }
  }
  
  /// Gets the full file path from a stored relative path
  /// On web, returns null (images stored in Firebase Storage)
  static Future<String?> getImagePath(String relativePath) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final appDir = await getApplicationDocumentsDirectory();
      final fullPath = path.join(appDir.path, relativePath);
      final file = io.File(fullPath);
      
      if (await file.exists()) {
        return fullPath;
      }
      
      return null;
    } catch (e) {
      print('Error getting image path: $e');
      return null;
    }
  }
  
  /// Gets image as bytes from stored path
  /// On web, returns null (images stored in Firebase Storage)
  static Future<Uint8List?> getImageBytes(String relativePath) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final fullPath = await getImagePath(relativePath);
      if (fullPath == null) return null;
      
      final file = io.File(fullPath);
      return await file.readAsBytes();
    } catch (e) {
      print('Error reading image bytes: $e');
      return null;
    }
  }
  
  /// Gets image as File from stored path
  /// On web, returns null (images stored in Firebase Storage)
  static Future<io.File?> getImageFile(String relativePath) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final fullPath = await getImagePath(relativePath);
      if (fullPath == null) return null;
      
      final file = io.File(fullPath);
      if (await file.exists()) {
        return file;
      }
      
      return null;
    } catch (e) {
      print('Error getting image file: $e');
      return null;
    }
  }
  
  /// Deletes an image from local storage
  /// On web, returns false (images stored in Firebase Storage)
  static Future<bool> deleteImage(String relativePath) async {
    if (kIsWeb) {
      return false;
    }
    try {
      final fullPath = await getImagePath(relativePath);
      if (fullPath == null) return false;
      
      final file = io.File(fullPath);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
      
      return false;
    } catch (e) {
      print('Error deleting image: $e');
      return false;
    }
  }
  
  /// Cleans up old images (older than specified days)
  /// On web, returns 0 (images stored in Firebase Storage)
  static Future<int> cleanupOldImages(int daysOld) async {
    if (kIsWeb) {
      return 0;
    }
    try {
      final imageDir = await _getImageDirectory('downtime');
      if (imageDir == null) return 0;
      
      final cutoffDate = DateTime.now().subtract(Duration(days: daysOld));
      int deletedCount = 0;
      
      await for (var entity in imageDir.list()) {
        if (entity is io.File) {
          final stat = await entity.stat();
          if (stat.modified.isBefore(cutoffDate)) {
            await entity.delete();
            deletedCount++;
          }
        }
      }
      
      return deletedCount;
    } catch (e) {
      print('Error cleaning up old images: $e');
      return 0;
    }
  }
  
  /// Gets the size of all stored images in bytes
  /// On web, returns 0 (images stored in Firebase Storage)
  static Future<int> getTotalStorageSize() async {
    if (kIsWeb) {
      return 0;
    }
    try {
      final imageDir = await _getImageDirectory('downtime');
      if (imageDir == null) return 0;
      
      int totalSize = 0;
      
      await for (var entity in imageDir.list()) {
        if (entity is io.File) {
          final stat = await entity.stat();
          totalSize += stat.size as int;
        }
      }
      
      return totalSize;
    } catch (e) {
      print('Error calculating storage size: $e');
      return 0;
    }
  }
  
  /// Clears all stored images from local storage
  /// On web, returns 0 (images stored in Firebase Storage)
  static Future<int> clearAllImages() async {
    if (kIsWeb) {
      return 0;
    }
    try {
      final imageDir = await _getImageDirectory('downtime');
      if (imageDir == null) return 0;
      
      int deletedCount = 0;
      
      await for (var entity in imageDir.list()) {
        if (entity is io.File) {
          try {
            await entity.delete();
            deletedCount++;
          } catch (e) {
            print('Error deleting image file: $e');
          }
        }
      }
      
      // Also try to delete the entire images directory
      try {
        final appDir = await getApplicationDocumentsDirectory();
        final imagesDir = io.Directory(path.join(appDir.path, 'images'));
        if (await imagesDir.exists()) {
          await imagesDir.delete(recursive: true);
        }
      } catch (e) {
        print('Error deleting images directory: $e');
        // Non-critical, continue
      }
      
      return deletedCount;
    } catch (e) {
      print('Error clearing all images: $e');
      return 0;
    }
  }

  /// Gets image path by eventId (searches for files starting with eventId)
  /// On web, returns null (images stored in Firebase Storage)
  static Future<String?> getImagePathByEventId(String eventId) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final imageDir = await _getImageDirectory('downtime');
      if (imageDir == null) return null;
      
      await for (var entity in imageDir.list()) {
        if (entity is io.File) {
          final fileName = path.basename(entity.path);
          // Filename format: {eventId}_{timestamp}.jpg
          if (fileName.startsWith('${eventId}_')) {
            final appDir = await getApplicationDocumentsDirectory();
            return path.join(appDir.path, 'images', 'downtime', fileName);
          }
        }
      }
      
      return null;
    } catch (e) {
      print('Error getting image path by eventId: $e');
      return null;
    }
  }

  /// Gets image file by eventId
  /// On web, returns null (images stored in Firebase Storage)
  static Future<io.File?> getImageFileByEventId(String eventId) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final fullPath = await getImagePathByEventId(eventId);
      if (fullPath == null) return null;
      
      final file = io.File(fullPath);
      if (await file.exists()) {
        return file;
      }
      
      return null;
    } catch (e) {
      print('Error getting image file by eventId: $e');
      return null;
    }
  }

  /// Gets image size in bytes for a given relative path
  /// On web, returns null (images stored in Firebase Storage)
  static Future<int?> getImageSize(String relativePath) async {
    if (kIsWeb) {
      return null;
    }
    try {
      final fullPath = await getImagePath(relativePath);
      if (fullPath == null) return null;
      
      final file = io.File(fullPath);
      if (await file.exists()) {
        return await file.length();
      }
      
      return null;
    } catch (e) {
      print('Error getting image size: $e');
      return null;
    }
  }

  /// Checks if an image exists for a given eventId
  static Future<bool> hasImageForEvent(String eventId) async {
    try {
      final imagePath = await getImagePathByEventId(eventId);
      return imagePath != null;
    } catch (e) {
      print('Error checking image existence: $e');
      return false;
    }
  }
}
