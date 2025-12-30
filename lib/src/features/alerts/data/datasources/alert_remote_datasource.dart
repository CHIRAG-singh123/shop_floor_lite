import '../../domain/entities/alert.dart';
import '../../../../core/network/api_client.dart';

class AlertRemoteDataSource {
  final ApiClient _apiClient;

  AlertRemoteDataSource({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<void> updateAlert(Alert alert) async {
    // Mock API call
    await Future.delayed(const Duration(milliseconds: 300));
    
    // In production: await _apiClient.put('/alerts/${alert.id}', data: {...});
  }
}
