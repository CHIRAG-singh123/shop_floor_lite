import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../constants/app_constants.dart';
import '../storage/local_image_storage.dart';

class StorageService {
  static Future<void> init() async {
    await Hive.initFlutter();
    
    // Open boxes as generic boxes
    await Hive.openBox('auth');
    await Hive.openBox(AppConstants.machinesBox);
    await Hive.openBox(AppConstants.downtimeBox);
    await Hive.openBox(AppConstants.maintenanceBox);
    await Hive.openBox(AppConstants.alertsBox);
    await Hive.openBox(AppConstants.operatorAlertsBox);
    await Hive.openBox(AppConstants.syncQueueBox);
  }
  
  static Box get authBox => Hive.box('auth');
  static Box get machinesBox => Hive.box(AppConstants.machinesBox);
  static Box get downtimeBox => Hive.box(AppConstants.downtimeBox);
  static Box get maintenanceBox => Hive.box(AppConstants.maintenanceBox);
  static Box get alertsBox => Hive.box(AppConstants.alertsBox);
  static Box get operatorAlertsBox => Hive.box(AppConstants.operatorAlertsBox);
  static Box get syncQueueBox => Hive.box(AppConstants.syncQueueBox);
  
  /// Force clear all storage - more aggressive than clearAllLocalData
  /// This also attempts to clear any cached Firebase Auth state
  static Future<void> forceClearEverything() async {
    try {
      // Clear all boxes
      await clearAllLocalData();
      
      // Additional: Try to clear any remaining secure storage keys
      const secureStorage = FlutterSecureStorage();
      try {
        await secureStorage.deleteAll(); // Delete all secure storage
      } catch (e) {
        // Some platforms may not support deleteAll, continue anyway
        debugPrint('Note: deleteAll not supported on this platform');
      }
    } catch (e) {
      throw Exception('Failed to force clear storage: $e');
    }
  }
  
  // Generic save/load methods
  static Future<void> save<T>(String boxName, String key, T item) async {
    final box = Hive.box(boxName);
    final json = _toJson(item);
    await box.put(key, json);
  }
  
  static T? load<T>(String boxName, String key, T Function(Map<String, dynamic>) fromJson) {
    final box = Hive.box(boxName);
    final json = box.get(key);
    if (json == null) return null;
    return fromJson(json as Map<String, dynamic>);
  }
  
  static List<T> loadAll<T>(String boxName, T Function(Map<String, dynamic>) fromJson) {
    final box = Hive.box(boxName);
    final items = <T>[];
    for (var key in box.keys) {
      final json = box.get(key);
      if (json != null) {
        try {
          items.add(fromJson(json as Map<String, dynamic>));
        } catch (e) {
          // Skip invalid items
        }
      }
    }
    return items;
  }
  
  static Future<void> delete(String boxName, String key) async {
    final box = Hive.box(boxName);
    await box.delete(key);
  }
  
  static Future<void> clear(String boxName) async {
    final box = Hive.box(boxName);
    await box.clear();
  }
  
  /// Clear all local storage data for a fresh start
  /// This includes:
  /// - All Hive boxes (machines, downtime, maintenance, alerts, operator_alerts, sync_queue)
  /// - Secure storage (auth tokens, user credentials)
  /// - Cached images
  /// Note: This will log the user out as it clears auth data
  static Future<void> clearAllLocalData() async {
    try {
      // Clear all Hive boxes
      await Hive.box(AppConstants.machinesBox).clear();
      await Hive.box(AppConstants.downtimeBox).clear();
      await Hive.box(AppConstants.maintenanceBox).clear();
      await Hive.box(AppConstants.alertsBox).clear();
      await Hive.box(AppConstants.operatorAlertsBox).clear();
      await Hive.box(AppConstants.syncQueueBox).clear();
      await Hive.box('auth').clear();
      
      // Clear secure storage (auth tokens, user credentials, mock JWT)
      const secureStorage = FlutterSecureStorage();
      await secureStorage.delete(key: AppConstants.userEmailKey);
      await secureStorage.delete(key: AppConstants.userRoleKey);
      await secureStorage.delete(key: AppConstants.tenantIdKey);
      await secureStorage.delete(key: AppConstants.authTokenKey);
      await secureStorage.delete(key: AppConstants.mockJWTKey);
      await secureStorage.delete(key: AppConstants.hasSelectedRoleKey);
      
      // Clear all cached images
      await LocalImageStorage.clearAllImages();
    } catch (e) {
      throw Exception('Failed to clear local storage: $e');
    }
  }
  
  static Map<String, dynamic> _toJson(dynamic item) {
    if (item is Map<String, dynamic>) {
      return item;
    }
    // For objects, convert to map
    // In production, use json_serializable
    return item as Map<String, dynamic>;
  }
}
