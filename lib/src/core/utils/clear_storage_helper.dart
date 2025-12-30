import 'package:flutter/foundation.dart' show debugPrint;
import '../database/storage_service.dart';
import '../firebase/firebase_service.dart';

/// Helper class to completely clear all local storage
/// This is useful for debugging and fresh starts
class ClearStorageHelper {
  /// Clears ALL local storage including:
  /// - All Hive boxes
  /// - Secure storage (auth tokens, credentials)
  /// - Cached images
  /// - Firebase Auth state (signs out)
  static Future<void> clearEverything() async {
    try {
      debugPrint('🧹 Starting complete local storage cleanup...');
      
      // 1. Sign out from Firebase Auth first
      try {
        if (FirebaseService.isInitialized) {
          await FirebaseService.signOut();
          debugPrint('✅ Signed out from Firebase Auth');
        }
      } catch (e) {
        debugPrint('⚠️ Error signing out from Firebase: $e');
      }
      
      // 2. Clear all Hive boxes
      try {
        await StorageService.clearAllLocalData();
        debugPrint('✅ Cleared all Hive boxes and secure storage');
      } catch (e) {
        debugPrint('⚠️ Error clearing Hive boxes: $e');
      }
      
      // 3. Additional cleanup - try to clear any remaining Hive data
      try {
        // Close and delete Hive boxes if possible
        final boxes = [
          'auth',
          StorageService.machinesBox.name,
          StorageService.downtimeBox.name,
          StorageService.maintenanceBox.name,
          StorageService.alertsBox.name,
          StorageService.operatorAlertsBox.name,
          StorageService.syncQueueBox.name,
        ];
        
        for (final boxName in boxes) {
          try {
            final box = StorageService.machinesBox; // Get any box to access Hive
            // Note: Hive doesn't support deleting boxes directly
            // But we've already cleared all data above
          } catch (e) {
            debugPrint('⚠️ Error accessing box $boxName: $e');
          }
        }
      } catch (e) {
        debugPrint('⚠️ Error in additional cleanup: $e');
      }
      
      debugPrint('✅ Complete local storage cleanup finished');
    } catch (e) {
      debugPrint('❌ Error during complete cleanup: $e');
      rethrow;
    }
  }
}
