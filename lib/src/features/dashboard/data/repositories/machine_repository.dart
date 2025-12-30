import 'package:flutter/foundation.dart' show debugPrint;
import '../../domain/entities/machine.dart';
import '../datasources/machine_local_datasource.dart';
import '../datasources/machine_firestore_datasource.dart';
import '../../../../core/sync/sync_engine.dart';
import '../../../../core/network/connectivity_service.dart';

class MachineRepository {
  final MachineLocalDataSource _localDataSource;
  final MachineFirestoreDataSource _firestoreDataSource;
  final SyncEngine _syncEngine;
  final ConnectivityService _connectivityService;

  MachineRepository({
    required MachineLocalDataSource localDataSource,
    required MachineFirestoreDataSource firestoreDataSource,
    required SyncEngine syncEngine,
    required ConnectivityService connectivityService,
  })  : _localDataSource = localDataSource,
        _firestoreDataSource = firestoreDataSource,
        _syncEngine = syncEngine,
        _connectivityService = connectivityService;

  Future<List<Machine>> getMachines(String tenantId) async {
    // Priority: Firestore (if online) → Local cache → Local seed (fallback)
    final isConnected = await _connectivityService.isConnected();
    
    if (isConnected) {
      try {
        // Try to fetch from Firestore first
        final firestoreMachines = await _firestoreDataSource.getMachines(tenantId);
        
        if (firestoreMachines.isNotEmpty) {
          // Update local cache with Firestore data
          for (var machine in firestoreMachines) {
            await _localDataSource.saveMachine(machine);
          }
          return firestoreMachines;
        }
      } catch (e) {
        // Firestore fetch failed, fall through to local data
        debugPrint('⚠️ Failed to fetch machines from Firestore: $e');
      }
    }
    
    // Fallback to local data
    var machines = await _localDataSource.getMachines(tenantId);
    
    // If local is also empty, seed with default data (offline fallback)
    if (machines.isEmpty) {
      await _seedMachines(tenantId);
      machines = await _localDataSource.getMachines(tenantId);
    }
    
    return machines;
  }

  Future<Machine?> getMachineById(String id, String tenantId) async {
    return await _localDataSource.getMachineById(id, tenantId);
  }

  /// Stream of machines with real-time updates (online) or local data (offline)
  Stream<List<Machine>> watchMachines(String tenantId) async* {
    // First emit local data immediately
    var localMachines = await _localDataSource.getMachines(tenantId);
    
    // If local is empty, try Firestore first
    if (localMachines.isEmpty) {
      final isConnected = await _connectivityService.isConnected();
      if (isConnected) {
        try {
          final firestoreMachines = await _firestoreDataSource.getMachines(tenantId);
          if (firestoreMachines.isNotEmpty) {
            // Update local cache with Firestore data
            for (var machine in firestoreMachines) {
              await _localDataSource.saveMachine(machine);
            }
            localMachines = firestoreMachines;
          }
        } catch (e) {
          debugPrint('⚠️ Failed to fetch machines from Firestore: $e');
        }
      }
      
      // If still empty, seed locally as fallback
      if (localMachines.isEmpty) {
        await _seedMachines(tenantId);
        localMachines = await _localDataSource.getMachines(tenantId);
      }
    }
    
    yield localMachines;

    // Then listen to Firestore if online
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await for (var firestoreMachines in _firestoreDataSource.watchMachines(tenantId)) {
          // Update local cache
          for (var machine in firestoreMachines) {
            await _localDataSource.saveMachine(machine);
          }
          yield firestoreMachines;
        }
      } catch (e) {
        // Fallback to local data if stream fails
        yield localMachines;
      }
    }
  }

  /// Stream of a single machine with real-time updates
  Stream<Machine?> watchMachineById(String id, String tenantId) async* {
    // First emit local data immediately
    var localMachine = await _localDataSource.getMachineById(id, tenantId);
    yield localMachine;

    // Then listen to Firestore if online
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await for (var machine in _firestoreDataSource.watchMachineById(id, tenantId)) {
          if (machine != null) {
            await _localDataSource.saveMachine(machine);
          }
          yield machine;
        }
      } catch (e) {
        // Fallback to local data if stream fails
        yield localMachine;
      }
    }
  }

  Future<void> updateMachineStatus(String id, MachineStatus status, String tenantId) async {
    final machine = await _localDataSource.getMachineById(id, tenantId);
    if (machine == null) return;

    final updated = machine.copyWith(status: status);
    await _localDataSource.saveMachine(updated);

    // Try to sync to Firestore
    final isConnected = await _connectivityService.isConnected();
    if (isConnected) {
      try {
        await _firestoreDataSource.updateMachineStatus(id, status, tenantId);
        // Also save to Firestore for consistency
        await _firestoreDataSource.saveMachine(updated);
      } catch (e) {
        // Queue for sync
        await _syncEngine.addToQueue(
          endpoint: 'machines/$id',
          method: 'PUT',
          payload: updated.toFirestore(),
        );
      }
    } else {
      // Queue for sync
      await _syncEngine.addToQueue(
        endpoint: 'machines/$id',
        method: 'PUT',
        payload: updated.toFirestore(),
      );
    }
  }

  Future<void> _seedMachines(String tenantId) async {
    final seedData = [
      {'id': 'M-101', 'name': 'Cutter 1', 'type': 'cutter', 'status': MachineStatus.run},
      {'id': 'M-102', 'name': 'Roller A', 'type': 'roller', 'status': MachineStatus.idle},
      {'id': 'M-103', 'name': 'Packing West', 'type': 'packer', 'status': MachineStatus.off},
    ];

    for (var data in seedData) {
      final machine = Machine(
        id: data['id'] as String,
        name: data['name'] as String,
        type: data['type'] as String,
        status: data['status'] as MachineStatus,
        tenantId: tenantId,
      );
      await _localDataSource.saveMachine(machine);
    }
  }
}
