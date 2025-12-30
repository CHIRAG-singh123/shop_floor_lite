import '../../domain/entities/machine.dart';
import '../../../../core/network/api_client.dart';

class MachineRemoteDataSource {
  final ApiClient _apiClient;

  MachineRemoteDataSource({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<List<Machine>> getMachines(String tenantId) async {
    // Mock API call
    await Future.delayed(const Duration(milliseconds: 500));
    
    // In production, this would be: await _apiClient.get('/machines?tenantId=$tenantId');
    return [];
  }

  Future<void> updateMachineStatus(String id, MachineStatus status, String tenantId) async {
    // Mock API call
    await Future.delayed(const Duration(milliseconds: 300));
    
    // In production: await _apiClient.put('/machines/$id/status', data: {...});
  }
}
