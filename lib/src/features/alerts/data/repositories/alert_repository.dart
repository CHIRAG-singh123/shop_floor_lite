import 'dart:async';
import 'package:uuid/uuid.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../domain/entities/alert.dart';
import '../datasources/alert_local_datasource.dart';
import '../datasources/alert_firestore_datasource.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../../core/network/connectivity_service.dart';

class AlertRepository {
  final AlertLocalDataSource _localDataSource;
  final AlertFirestoreDataSource _firestoreDataSource;
  final SyncEngine _syncEngine;
  final ConnectivityService _connectivityService;
  final _uuid = const Uuid();
  Timer? _alertGeneratorTimer;

  AlertRepository({
    required AlertLocalDataSource localDataSource,
    required AlertFirestoreDataSource firestoreDataSource,
    required SyncEngine syncEngine,
    required ConnectivityService connectivityService,
  })  : _localDataSource = localDataSource,
        _firestoreDataSource = firestoreDataSource,
        _syncEngine = syncEngine,
        _connectivityService = connectivityService;

  void startAlertGeneration(String tenantId) {
    _alertGeneratorTimer?.cancel();
    _alertGeneratorTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      _generateRandomAlert(tenantId);
    });
  }

  void stopAlertGeneration() {
    _alertGeneratorTimer?.cancel();
    _alertGeneratorTimer = null;
  }

  Future<void> _generateRandomAlert(String tenantId) async {
    final machines = await _localDataSource.getMachineIds(tenantId);
    if (machines.isEmpty) return;

    final randomMachine = machines[DateTime.now().millisecond % machines.length];
    final alertTypes = [
      {'title': 'Temperature Alert', 'message': 'High temperature detected'},
      {'title': 'Pressure Warning', 'message': 'Pressure above threshold'},
      {'title': 'Vibration Alert', 'message': 'Unusual vibration detected'},
    ];

    final randomType = alertTypes[DateTime.now().second % alertTypes.length];
    
    final alert = Alert(
      id: _uuid.v4(),
      machineId: randomMachine,
      tenantId: tenantId,
      title: randomType['title']!,
      message: randomType['message']!,
      status: AlertStatus.created,
      createdAt: DateTime.now(),
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.saveAlert(alert);
        debugPrint('✅ Alert generated and saved to Firebase: ${alert.id}');
      } catch (e) {
        debugPrint('⚠️ Failed to save alert to Firebase: $e');
        // Queue for sync if Firestore fails
        await _syncEngine.addToQueue(
          endpoint: 'alerts/${alert.id}',
          method: 'POST',
          payload: alert.toFirestore(),
        );
      }
    } else {
      // Queue for sync when online
      await _syncEngine.addToQueue(
        endpoint: 'alerts/${alert.id}',
        method: 'POST',
        payload: alert.toFirestore(),
      );
    }
    
    // Keep in local cache for offline access
    await _localDataSource.saveAlert(alert);
  }

  Future<List<Alert>> getAlerts(String tenantId, {AlertStatus? status}) async {
    debugPrint('📥 [AlertRepository] getAlerts called');
    debugPrint('   - tenantId: $tenantId');
    debugPrint('   - status: ${status?.name}');
    
    // Validate tenantId
    if (tenantId.isEmpty) {
      debugPrint('❌ [AlertRepository] Invalid tenantId: empty string');
      throw Exception('Invalid tenantId: cannot be empty');
    }
    
    // Primary source: Firebase Firestore
    final isConnected = await _connectivityService.isConnected();
    debugPrint('   - isConnected: $isConnected');
    
    if (isConnected) {
      try {
        debugPrint('   - Fetching from Firebase...');
        final alerts = await _firestoreDataSource.getAlerts(tenantId, status: status);
        debugPrint('✅ [AlertRepository] Fetched ${alerts.length} alerts from Firebase');
        
        // Merge with local unsynced alerts
        debugPrint('   - Checking local cache for unsynced alerts...');
        final localAlerts = await _localDataSource.getAlerts(tenantId, status: status);
        final firestoreIds = alerts.map((a) => a.id).toSet();
        final unsyncedLocal = localAlerts.where((a) => !a.isSynced || !firestoreIds.contains(a.id)).toList();
        debugPrint('   - Found ${unsyncedLocal.length} unsynced alerts in local cache');
        
        final allAlerts = [...alerts, ...unsyncedLocal];
        allAlerts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        
        debugPrint('✅ [AlertRepository] Returning ${allAlerts.length} total alerts');
        return allAlerts;
      } catch (e, stackTrace) {
        debugPrint('❌ [AlertRepository] Failed to fetch from Firebase: $e');
        debugPrint('   Stack trace: $stackTrace');
        debugPrint('   Falling back to local cache...');
        // Fall through to local cache
      }
    }
    
    // Fallback: Local cache (offline mode)
    debugPrint('⚠️ [AlertRepository] Using local cache for alerts (offline mode)');
    final localAlerts = await _localDataSource.getAlerts(tenantId, status: status);
    debugPrint('✅ [AlertRepository] Returning ${localAlerts.length} alerts from local cache');
    return localAlerts;
  }

  Future<void> acknowledgeAlert(String alertId, String supervisorEmail, String tenantId) async {
    // Try local first, then Firebase
    Alert? alert = await _localDataSource.getAlertById(alertId);
    
    if (alert == null) {
      final isConnected = await _connectivityService.isConnected();
      if (isConnected) {
        try {
          alert = await _firestoreDataSource.getAlertById(alertId);
        } catch (e) {
          debugPrint('⚠️ Could not fetch alert from Firebase: $e');
        }
      }
    }
    
    if (alert == null) throw Exception('Alert not found');

    final updated = alert.copyWith(
      status: AlertStatus.acknowledged,
      acknowledgedBy: supervisorEmail,
      acknowledgedAt: DateTime.now(),
    );

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.updateAlert(updated);
        debugPrint('✅ Alert acknowledged and saved to Firebase: $alertId');
        final synced = updated.copyWith(isSynced: true);
        await _localDataSource.saveAlert(synced);
        return;
      } catch (e) {
        debugPrint('⚠️ Failed to acknowledge alert in Firebase: $e');
        await _syncEngine.addToQueue(
          endpoint: 'alerts/$alertId',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      await _syncEngine.addToQueue(
        endpoint: 'alerts/$alertId',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }

    // Keep in local cache
    await _localDataSource.saveAlert(updated);
  }

  Future<void> clearAlert(String alertId, String tenantId) async {
    // Try local first, then Firebase
    Alert? alert = await _localDataSource.getAlertById(alertId);
    
    if (alert == null) {
      final isConnected = await _connectivityService.isConnected();
      if (isConnected) {
        try {
          alert = await _firestoreDataSource.getAlertById(alertId);
        } catch (e) {
          debugPrint('⚠️ Could not fetch alert from Firebase: $e');
        }
      }
    }
    
    if (alert == null) throw Exception('Alert not found');

    final updated = alert.copyWith(status: AlertStatus.cleared);

    // Save to Firebase immediately (primary source)
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.updateAlert(updated);
        debugPrint('✅ Alert cleared and saved to Firebase: $alertId');
        final synced = updated.copyWith(isSynced: true);
        await _localDataSource.saveAlert(synced);
        return;
      } catch (e) {
        debugPrint('⚠️ Failed to clear alert in Firebase: $e');
        await _syncEngine.addToQueue(
          endpoint: 'alerts/$alertId',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      await _syncEngine.addToQueue(
        endpoint: 'alerts/$alertId',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }

    // Keep in local cache
    await _localDataSource.saveAlert(updated);
  }
}
