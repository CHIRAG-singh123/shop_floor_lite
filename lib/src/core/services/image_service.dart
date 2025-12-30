import 'dart:io' if (dart.library.html) '../storage/local_image_storage_stub.dart' as io;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:dio/dio.dart';
import '../storage/local_image_storage.dart';
import '../storage/firebase_storage_service.dart';
import '../utils/image_utils.dart';
import '../constants/app_constants.dart';

/// Unified service for image handling: compression, saving, and retrieval
/// 
/// This service provides a single interface for all image operations,
/// ensuring images are properly compressed, stored locally, and can be
/// retrieved when needed.
class ImageService {
  /// Compresses and saves an image for a downtime event
  /// 
  /// On web: Uploads directly to Firebase Storage and returns the download URL
  /// On mobile: Saves locally and returns the local path
  /// Returns null if compression/saving fails
  static Future<String?> compressAndSaveImage(
    io.File imageFile,
    String eventId, {
    FirebaseStorageService? firebaseStorageService,
    String? tenantId,
  }) async {
    try {
      // Compress image with fallback
      final result = await ImageUtils.compressImageWithFallback(
        imageFile,
        eventId,
      );

      if (!result.success) {
        print('Image compression/saving failed: ${result.errorMessage}');
        return null;
      }

      // Get compressed bytes (prefer compressed, fallback to original)
      Uint8List? imageBytes;
      if (result.hasCompressedBytes) {
        imageBytes = result.compressedBytes;
      } else if (result.hasLocalPath && !kIsWeb) {
        // On mobile, if we have a local path, read the bytes
        try {
          final file = io.File(result.localImagePath!);
          imageBytes = await file.readAsBytes();
        } catch (e) {
          print('Error reading image bytes from local path: $e');
        }
      }

      if (imageBytes == null) {
        print('No image bytes available for saving');
        return null;
      }

      final sizeInKB = imageBytes.length / 1024.0;
      if (sizeInKB > AppConstants.maxImageSizeKB) {
        print('Warning: Image size ($sizeInKB KB) exceeds max (${AppConstants.maxImageSizeKB} KB)');
        // Still save it, but log the warning
      }

      // Platform-specific handling
      if (kIsWeb) {
        // On web: Upload directly to Firebase Storage
        if (firebaseStorageService == null || tenantId == null) {
          print('FirebaseStorageService and tenantId required for web image upload');
          return null;
        }

        final storagePath = FirebaseStorageService.generateDowntimeImagePath(eventId);
        final downloadUrl = await firebaseStorageService.uploadImage(imageBytes, storagePath);
        
        if (downloadUrl != null) {
          print('Image uploaded to Firebase Storage: $downloadUrl');
          // Return the download URL as the "path" for web
          return downloadUrl;
        } else {
          print('Failed to upload image to Firebase Storage');
          return null;
        }
      } else {
        // On mobile: Save locally
        final localPath = await LocalImageStorage.saveImageBytes(
          imageBytes,
          eventId,
        );
        return localPath;
      }
    } catch (e) {
      print('Error in compressAndSaveImage: $e');
      return null;
    }
  }

  /// Retrieves an image file by eventId
  /// 
  /// Returns the File if found, null otherwise
  static Future<io.File?> getImageByEventId(String eventId) async {
    try {
      return await LocalImageStorage.getImageFileByEventId(eventId);
    } catch (e) {
      print('Error getting image by eventId: $e');
      return null;
    }
  }

  /// Retrieves an image file by local path (from Firebase)
  /// 
  /// This is used when loading images from Firebase data
  static Future<io.File?> getImageByPath(String? localImagePath) async {
    if (localImagePath == null || localImagePath.isEmpty) {
      return null;
    }

    try {
      return await LocalImageStorage.getImageFile(localImagePath);
    } catch (e) {
      print('Error getting image by path: $e');
      return null;
    }
  }

  /// Retrieves image bytes by path
  /// On web: If path is a URL (starts with http/https), downloads from URL
  /// On mobile: Reads from local storage
  static Future<Uint8List?> getImageBytesByPath(
    String? localImagePath, {
    FirebaseStorageService? firebaseStorageService,
  }) async {
    if (localImagePath == null || localImagePath.isEmpty) {
      return null;
    }

    try {
      // On web, check if it's a Firebase Storage URL
      if (kIsWeb && (localImagePath.startsWith('http://') || localImagePath.startsWith('https://'))) {
        // Download from URL using dio
        try {
          final dio = Dio();
          final response = await dio.get<Uint8List>(
            localImagePath,
            options: Options(responseType: ResponseType.bytes),
          );
          if (response.statusCode == 200 && response.data != null) {
            return response.data;
          }
        } catch (e) {
          print('Error downloading image from URL: $e');
          return null;
        }
      }
      
      // Try local storage (works on mobile, returns null on web)
      return await LocalImageStorage.getImageBytes(localImagePath);
    } catch (e) {
      print('Error getting image bytes by path: $e');
      return null;
    }
  }

  /// Checks if an image exists for an event
  static Future<bool> hasImage(String? localImagePath) async {
    if (localImagePath == null || localImagePath.isEmpty) {
      return false;
    }

    try {
      final fullPath = await LocalImageStorage.getImagePath(localImagePath);
      return fullPath != null;
    } catch (e) {
      print('Error checking image existence: $e');
      return false;
    }
  }

  /// Gets image size in KB
  /// On web: If path is a URL, downloads and calculates size
  /// On mobile: Reads from local storage
  static Future<double?> getImageSizeInKB(String? localImagePath) async {
    if (localImagePath == null || localImagePath.isEmpty) {
      return null;
    }

    try {
      // On web, if it's a URL, download and get size
      if (kIsWeb && (localImagePath.startsWith('http://') || localImagePath.startsWith('https://'))) {
        final bytes = await getImageBytesByPath(localImagePath);
        if (bytes != null) {
          return bytes.length / 1024.0;
        }
        return null;
      }
      
      // Try local storage (works on mobile, returns null on web)
      final sizeInBytes = await LocalImageStorage.getImageSize(localImagePath);
      if (sizeInBytes == null) return null;
      return sizeInBytes / 1024.0;
    } catch (e) {
      print('Error getting image size: $e');
      return null;
    }
  }

  /// Deletes an image by path
  /// 
  /// Used for cleanup after successful sync or when image is no longer needed
  static Future<bool> deleteImage(String? localImagePath) async {
    if (localImagePath == null || localImagePath.isEmpty) {
      return false;
    }

    try {
      return await LocalImageStorage.deleteImage(localImagePath);
    } catch (e) {
      print('Error deleting image: $e');
      return false;
    }
  }

  /// Validates that an image file exists and is readable
  static Future<bool> validateImage(String? localImagePath) async {
    if (localImagePath == null || localImagePath.isEmpty) {
      return false;
    }

    try {
      final file = await LocalImageStorage.getImageFile(localImagePath);
      if (file == null) return false;

      // Check if file exists and is readable
      if (!await file.exists()) return false;

      // Check if file has content
      final size = await file.length();
      return size > 0;
    } catch (e) {
      print('Error validating image: $e');
      return false;
    }
  }
}
