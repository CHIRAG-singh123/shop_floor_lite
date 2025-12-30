import '../../domain/entities/downtime_event.dart';
import '../../../../core/network/api_client.dart';

class DowntimeRemoteDataSource {
  final ApiClient _apiClient;

  DowntimeRemoteDataSource({required ApiClient apiClient}) : _apiClient = apiClient;

  Future<void> saveDowntimeEvent(DowntimeEvent event) async {
    // Mock API call
    await Future.delayed(const Duration(milliseconds: 500));
    
    // In production: await _apiClient.post('/downtime', data: {...});
  }
}
