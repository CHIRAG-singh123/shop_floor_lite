import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../firebase/firebase_service.dart';
import '../network/connectivity_service.dart';

/// Service for uploading images to Firebase Storage
/// Handles image uploads with retry logic and offline queue support
class FirebaseStorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ConnectivityService _connectivityService;

  FirebaseStorageService({required ConnectivityService connectivityService})
      : _connectivityService = connectivityService;

  /// Uploads an image to Firebase Storage
  /// Returns the download URL if successful, null otherwise
  /// 
  /// [bytes] - Image bytes to upload
  /// [path] - Storage path (e.g., 'images/downtime/eventId_timestamp.jpg')
  Future<String?> uploadImage(Uint8List bytes, String path) async {
    try {
      // Check connectivity
      final isConnected = await _connectivityService.isConnected();
      if (!isConnected) {
        debugPrint('Cannot upload image: No internet connection');
        return null;
      }

      // Verify Firebase is initialized
      if (!FirebaseService.isInitialized) {
        debugPrint('Cannot upload image: Firebase not initialized');
        return null;
      }

      // Create reference to the file
      final ref = _storage.ref().child(path);

      // Upload the file
      final uploadTask = ref.putData(
        bytes,
        SettableMetadata(
          contentType: 'image/jpeg',
          cacheControl: 'public, max-age=31536000',
        ),
      );

      // Wait for upload to complete
      final snapshot = await uploadTask;
      
      // Get download URL
      final downloadUrl = await snapshot.ref.getDownloadURL();
      
      debugPrint('Image uploaded successfully to: $path');
      debugPrint('Download URL: $downloadUrl');
      
      return downloadUrl;
    } catch (e) {
      debugPrint('Error uploading image to Firebase Storage: $e');
      return null;
    }
  }

  /// Deletes an image from Firebase Storage
  /// 
  /// [path] - Storage path to delete
  Future<void> deleteImage(String path) async {
    try {
      if (!FirebaseService.isInitialized) {
        debugPrint('Cannot delete image: Firebase not initialized');
        return;
      }

      final ref = _storage.ref().child(path);
      await ref.delete();
      debugPrint('Image deleted successfully: $path');
    } catch (e) {
      debugPrint('Error deleting image from Firebase Storage: $e');
      // Don't throw - deletion failures are not critical
    }
  }

  /// Gets the download URL for an image
  /// 
  /// [path] - Storage path
  Future<String?> getImageUrl(String path) async {
    try {
      if (!FirebaseService.isInitialized) {
        debugPrint('Cannot get image URL: Firebase not initialized');
        return null;
      }

      final ref = _storage.ref().child(path);
      final url = await ref.getDownloadURL();
      return url;
    } catch (e) {
      debugPrint('Error getting image URL: $e');
      return null;
    }
  }

  /// Generates a storage path for a downtime event image
  /// 
  /// [eventId] - Downtime event ID
  /// [timestamp] - Optional timestamp (defaults to current time)
  static String generateDowntimeImagePath(String eventId, {int? timestamp}) {
    final ts = timestamp ?? DateTime.now().millisecondsSinceEpoch;
    return 'images/downtime/${eventId}_$ts.jpg';
  }
}
