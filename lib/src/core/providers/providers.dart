import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../network/connectivity_service.dart';
import '../sync/sync_engine.dart';
import '../../features/auth/data/repositories/auth_repository.dart';
import '../../features/auth/data/datasources/auth_local_datasource.dart';
import '../../features/dashboard/data/repositories/machine_repository.dart';
import '../../features/dashboard/data/datasources/machine_local_datasource.dart';
import '../../features/dashboard/data/datasources/machine_firestore_datasource.dart';
import '../../features/downtime/data/repositories/downtime_repository.dart';
import '../../features/downtime/data/datasources/downtime_local_datasource.dart';
import '../../features/downtime/data/datasources/downtime_firestore_datasource.dart';
import '../../features/maintenance/data/repositories/maintenance_repository.dart';
import '../../features/maintenance/data/datasources/maintenance_local_datasource.dart';
import '../../features/maintenance/data/datasources/maintenance_firestore_datasource.dart';
import '../../features/alerts/data/repositories/alert_repository.dart';
import '../../features/alerts/data/datasources/alert_local_datasource.dart';
import '../../features/alerts/data/datasources/alert_firestore_datasource.dart';
import '../../features/operator_alerts/data/repositories/operator_alert_repository.dart';
import '../../features/operator_alerts/data/datasources/operator_alert_local_datasource.dart';
import '../../features/operator_alerts/data/datasources/operator_alert_firestore_datasource.dart';
import '../../features/operator_management/data/repositories/operator_repository.dart';
import '../../features/operator_management/data/datasources/operator_firestore_datasource.dart';
import '../../features/reports/data/repositories/reports_repository.dart';
import '../../features/history/data/repositories/history_repository.dart';
import '../storage/firebase_storage_service.dart';

// Core Providers
final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(() => service.dispose());
  return service;
});

final syncEngineProvider = Provider<SyncEngine>((ref) {
  return SyncEngine(
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

final firebaseStorageServiceProvider = Provider<FirebaseStorageService>((ref) {
  return FirebaseStorageService(
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// Auth Providers
final authLocalDataSourceProvider = Provider<AuthLocalDataSource>((ref) => AuthLocalDataSource());

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    localDataSource: ref.watch(authLocalDataSourceProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// Machine Providers
final machineLocalDataSourceProvider = Provider<MachineLocalDataSource>((ref) => MachineLocalDataSource());

final machineFirestoreDataSourceProvider = Provider<MachineFirestoreDataSource>((ref) => MachineFirestoreDataSource());

final machineRepositoryProvider = Provider<MachineRepository>((ref) {
  return MachineRepository(
    localDataSource: ref.watch(machineLocalDataSourceProvider),
    firestoreDataSource: ref.watch(machineFirestoreDataSourceProvider),
    syncEngine: ref.watch(syncEngineProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// Downtime Providers
final downtimeLocalDataSourceProvider = Provider<DowntimeLocalDataSource>((ref) => DowntimeLocalDataSource());

final downtimeFirestoreDataSourceProvider = Provider<DowntimeFirestoreDataSource>((ref) => DowntimeFirestoreDataSource());

final downtimeRepositoryProvider = Provider<DowntimeRepository>((ref) {
  return DowntimeRepository(
    localDataSource: ref.watch(downtimeLocalDataSourceProvider),
    firestoreDataSource: ref.watch(downtimeFirestoreDataSourceProvider),
    syncEngine: ref.watch(syncEngineProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// Maintenance Providers
final maintenanceLocalDataSourceProvider = Provider<MaintenanceLocalDataSource>((ref) => MaintenanceLocalDataSource());

final maintenanceFirestoreDataSourceProvider = Provider<MaintenanceFirestoreDataSource>((ref) => MaintenanceFirestoreDataSource());

final maintenanceRepositoryProvider = Provider<MaintenanceRepository>((ref) {
  return MaintenanceRepository(
    localDataSource: ref.watch(maintenanceLocalDataSourceProvider),
    firestoreDataSource: ref.watch(maintenanceFirestoreDataSourceProvider),
    syncEngine: ref.watch(syncEngineProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// Alert Providers
final alertLocalDataSourceProvider = Provider<AlertLocalDataSource>((ref) => AlertLocalDataSource());

final alertFirestoreDataSourceProvider = Provider<AlertFirestoreDataSource>((ref) => AlertFirestoreDataSource());

final alertRepositoryProvider = Provider<AlertRepository>((ref) {
  return AlertRepository(
    localDataSource: ref.watch(alertLocalDataSourceProvider),
    firestoreDataSource: ref.watch(alertFirestoreDataSourceProvider),
    syncEngine: ref.watch(syncEngineProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// Reports Providers
final reportsRepositoryProvider = Provider<ReportsRepository>((ref) {
  return ReportsRepository(
    downtimeRepository: ref.watch(downtimeRepositoryProvider),
    alertRepository: ref.watch(alertRepositoryProvider),
  );
});

// Operator Alert Providers
final operatorAlertLocalDataSourceProvider = Provider<OperatorAlertLocalDataSource>((ref) => OperatorAlertLocalDataSource());

final operatorAlertFirestoreDataSourceProvider = Provider<OperatorAlertFirestoreDataSource>((ref) => OperatorAlertFirestoreDataSource());

final operatorAlertRepositoryProvider = Provider<OperatorAlertRepository>((ref) {
  return OperatorAlertRepository(
    localDataSource: ref.watch(operatorAlertLocalDataSourceProvider),
    firestoreDataSource: ref.watch(operatorAlertFirestoreDataSourceProvider),
    syncEngine: ref.watch(syncEngineProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
    alertFirestoreDataSource: ref.watch(alertFirestoreDataSourceProvider),
  );
});

// Operator Management Providers
final operatorFirestoreDataSourceProvider = Provider<OperatorFirestoreDataSource>((ref) => OperatorFirestoreDataSource());

final operatorRepositoryProvider = Provider<OperatorRepository>((ref) {
  return OperatorRepository(
    firestoreDataSource: ref.watch(operatorFirestoreDataSourceProvider),
    downtimeRepository: ref.watch(downtimeRepositoryProvider),
    maintenanceRepository: ref.watch(maintenanceRepositoryProvider),
    operatorAlertRepository: ref.watch(operatorAlertRepositoryProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});

// History Providers
final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return HistoryRepository(
    downtimeLocal: ref.watch(downtimeLocalDataSourceProvider),
    downtimeFirestore: ref.watch(downtimeFirestoreDataSourceProvider),
    maintenanceLocal: ref.watch(maintenanceLocalDataSourceProvider),
    maintenanceFirestore: ref.watch(maintenanceFirestoreDataSourceProvider),
    alertLocal: ref.watch(alertLocalDataSourceProvider),
    alertFirestore: ref.watch(alertFirestoreDataSourceProvider),
    machineLocal: ref.watch(machineLocalDataSourceProvider),
    connectivityService: ref.watch(connectivityServiceProvider),
  );
});
