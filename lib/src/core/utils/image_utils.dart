import 'dart:convert';
import 'dart:io' if (dart.library.html) '../storage/local_image_storage_stub.dart' as io;
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../constants/app_constants.dart';
import '../storage/local_image_storage.dart';

/// Result of image compression/processing
class ImageProcessResult {
  final Uint8List? compressedBytes;
  final String? localImagePath;
  final bool success;
  final String? errorMessage;
  final double? sizeInKB;

  ImageProcessResult({
    this.compressedBytes,
    this.localImagePath,
    required this.success,
    this.errorMessage,
    this.sizeInKB,
  });

  bool get hasCompressedBytes => compressedBytes != null;
  bool get hasLocalPath => localImagePath != null;
}

class ImageUtils {
  /// Compresses an image with fallback to local storage
  /// Returns ImageProcessResult with either compressed bytes or local path
  static Future<ImageProcessResult> compressImageWithFallback(
    io.File imageFile,
    String eventId,
  ) async {
    try {
      // First, try compression
      final compressed = await compressImage(imageFile);
      
      if (compressed != null) {
        final sizeInKB = compressed.length / 1024.0;
        return ImageProcessResult(
          compressedBytes: compressed,
          success: true,
          sizeInKB: sizeInKB,
        );
      }
      
      // Compression failed, try to save original to local storage
      print('Image compression failed, attempting to save original to local storage');
      final localPath = await LocalImageStorage.saveImage(imageFile, eventId);
      
      if (localPath != null) {
        final fileSize = await imageFile.length();
        final sizeInKB = fileSize / 1024.0;
        return ImageProcessResult(
          localImagePath: localPath,
          success: true,
          sizeInKB: sizeInKB,
        );
      }
      
      // Both compression and local storage failed, try to read as bytes and store
      try {
        final originalBytes = await imageFile.readAsBytes();
        final localPath = await LocalImageStorage.saveImageBytes(originalBytes, eventId);
        
        if (localPath != null) {
          final sizeInKB = originalBytes.length / 1024.0;
          return ImageProcessResult(
            localImagePath: localPath,
            success: true,
            sizeInKB: sizeInKB,
          );
        }
      } catch (e) {
        print('Error reading image as bytes: $e');
      }
      
      return ImageProcessResult(
        success: false,
        errorMessage: 'Failed to compress or save image',
      );
    } catch (e) {
      print('Error in compressImageWithFallback: $e');
      return ImageProcessResult(
        success: false,
        errorMessage: e.toString(),
      );
    }
  }

  /// Compresses an image file (original method, kept for backward compatibility)
  static Future<Uint8List?> compressImage(io.File imageFile) async {
    try {
      if (!await imageFile.exists()) {
        print('Image file does not exist: ${imageFile.path}');
        return null;
      }

      final filePath = imageFile.absolute.path;
      final tempDir = await getTemporaryDirectory();
      final lastModified = await imageFile.lastModified();
      final targetPath = path.join(
        tempDir.path,
        'compressed_${lastModified.millisecondsSinceEpoch}.jpg',
      );
      
      // Progressive compression: start with reasonable quality and reduce if needed
      int quality = AppConstants.imageQuality;
      int maxWidth = 1024;
      int maxHeight = 1024;
      
      Uint8List? compressedBytes;
      String? lastCompressedFilePath;
      
      // Try up to 5 compression attempts with decreasing quality/size
      for (int attempt = 0; attempt < 5; attempt++) {
        try {
          final compressedFile = await FlutterImageCompress.compressAndGetFile(
            filePath,
            targetPath,
            quality: quality,
            minWidth: maxWidth,
            minHeight: maxHeight,
          );
          
          if (compressedFile == null) {
            print('Compression attempt $attempt returned null');
            break;
          }
          
          // Handle both File (mobile) and XFile (web) return types
          // compressAndGetFile returns dynamic - can be File or XFile depending on platform
          // Both have .path and .readAsBytes() methods, so we use dynamic typing
          final dynamic file = compressedFile;
          String compressedPath;
          Uint8List bytes;
          
          try {
            // Access path property (works for both File and XFile)
            compressedPath = file.path;
            // Call readAsBytes() method (works for both File and XFile)
            bytes = await file.readAsBytes();
          } catch (e) {
            print('Error reading compressed file: $e');
            // Fallback: use compressWithFile which returns Uint8List directly
            final fallbackBytes = await FlutterImageCompress.compressWithFile(
              filePath,
              quality: quality,
              minWidth: maxWidth,
              minHeight: maxHeight,
            );
            if (fallbackBytes != null) {
              compressedBytes = fallbackBytes;
              lastCompressedFilePath = targetPath;
              final sizeInKB = fallbackBytes.length / 1024;
              if (sizeInKB <= AppConstants.maxImageSizeKB) {
                return fallbackBytes;
              }
              continue; // Try next attempt with lower quality
            }
            break;
          }
          
          compressedBytes = bytes;
          lastCompressedFilePath = compressedPath;
          final sizeInKB = compressedBytes.length / 1024;
          
          // If within limit, return
          if (sizeInKB <= AppConstants.maxImageSizeKB) {
            print('Image compressed successfully: ${sizeInKB.toStringAsFixed(1)} KB');
            return compressedBytes;
          }
          
          print('Compressed size ${sizeInKB.toStringAsFixed(1)} KB exceeds limit, trying again with lower quality');
          
          // Reduce quality and size for next attempt
          quality = (quality * 0.7).round().clamp(30, 100);
          maxWidth = (maxWidth * 0.8).round().clamp(400, 2048);
          maxHeight = (maxHeight * 0.8).round().clamp(400, 2048);
        } catch (e) {
          print('Compression attempt $attempt failed: $e');
          if (attempt == 4) {
            // Last attempt failed, break
            break;
          }
        }
      }
      
      // Final attempt: very aggressive compression if we have a compressed file
      if (lastCompressedFilePath != null) {
        try {
          // Check if file exists (only on non-web platforms)
          if (!kIsWeb) {
            final file = io.File(lastCompressedFilePath);
            if (!await file.exists()) {
              // Skip if file doesn't exist
              if (compressedBytes != null) {
                final sizeInKB = compressedBytes.length / 1024;
                print('Returning compressed image (${sizeInKB.toStringAsFixed(1)} KB) even though it exceeds limit');
                return compressedBytes;
              }
              return null;
            }
          }
          
          final finalCompressed = await FlutterImageCompress.compressWithFile(
            lastCompressedFilePath,
            quality: 40,
            minWidth: 600,
            minHeight: 600,
          );
          
          if (finalCompressed != null) {
            final finalSizeInKB = finalCompressed.length / 1024;
            print('Final aggressive compression: ${finalSizeInKB.toStringAsFixed(1)} KB');
            if (finalSizeInKB <= AppConstants.maxImageSizeKB) {
              return finalCompressed;
            }
            // If still too large, return it anyway (better than nothing)
            print('Warning: Final compressed image still exceeds limit but returning anyway');
            return finalCompressed;
          }
        } catch (e) {
          print('Final compression attempt failed: $e');
        }
      }
      
      // Return last compressed version even if slightly over limit
      if (compressedBytes != null) {
        final sizeInKB = compressedBytes.length / 1024;
        print('Returning compressed image (${sizeInKB.toStringAsFixed(1)} KB) even though it exceeds limit');
        return compressedBytes;
      }
      
      print('All compression attempts failed');
      return null;
    } catch (e) {
      print('Error in compressImage: $e');
      return null;
    }
  }
  
  static String bytesToBase64(Uint8List bytes) {
    return base64Encode(bytes);
  }
  
  static Uint8List base64ToBytes(String base64) {
    return base64Decode(base64);
  }
  
  /// Gets image bytes from either Base64 string or local path
  static Future<Uint8List?> getImageBytes({
    String? base64,
    String? localPath,
  }) async {
    if (base64 != null && base64.isNotEmpty) {
      try {
        return base64ToBytes(base64);
      } catch (e) {
        print('Error decoding base64 image: $e');
      }
    }
    
    if (localPath != null && localPath.isNotEmpty) {
      return await LocalImageStorage.getImageBytes(localPath);
    }
    
    return null;
  }
}
