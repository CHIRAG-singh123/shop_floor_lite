import '../../domain/entities/machine.dart';
import '../../../../core/database/storage_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/json_utils.dart';
import 'dart:convert';

class MachineLocalDataSource {
  Future<List<Machine>> getMachines(String tenantId) async {
    final box = StorageService.machinesBox;
    final machines = <Machine>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        if (data['tenantId'] == tenantId) {
          machines.add(_fromJson(data));
        }
      } catch (e) {
        print('Error loading machine $key: $e');
        continue;
      }
    }
    
    return machines;
  }

  Future<Machine?> getMachineById(String id, String tenantId) async {
    try {
      final box = StorageService.machinesBox;
      final json = box.get(id);
      if (json == null) return null;
      
      final data = json is String 
          ? JsonUtils.safeJsonDecode(json)
          : JsonUtils.ensureStringMap(json);
      if (data['tenantId'] != tenantId) return null;
      
      return _fromJson(data);
    } catch (e) {
      print('Error loading machine $id: $e');
      return null;
    }
  }

  Future<void> saveMachine(Machine machine) async {
    await StorageService.save(
      AppConstants.machinesBox,
      machine.id,
      _toJson(machine),
    );
  }

  Machine _fromJson(Map<String, dynamic> json) {
    return Machine(
      id: json['id'] as String,
      name: json['name'] as String,
      type: json['type'] as String,
      status: MachineStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => MachineStatus.off,
      ),
      tenantId: json['tenantId'] as String,
    );
  }

  Map<String, dynamic> _toJson(Machine machine) {
    return {
      'id': machine.id,
      'name': machine.name,
      'type': machine.type,
      'status': machine.status.name,
      'tenantId': machine.tenantId,
    };
  }
}
