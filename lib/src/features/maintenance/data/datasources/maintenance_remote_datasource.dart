import '../../domain/entities/maintenance_task.dart';
import '../../../../core/network/api_client.dart';

class MaintenanceRemoteDataSource {
  final ApiClient _apiClient;

  MaintenanceRemoteDataSource({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<void> updateTask(MaintenanceTask task) async {
    // Mock API call
    await Future.delayed(const Duration(milliseconds: 300));
    
    // In production: await _apiClient.put('/maintenance/tasks/${task.id}', data: {...});
  }
}
