import 'dart:convert';
import '../../domain/entities/maintenance_task.dart';
import '../../../../core/database/storage_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/utils/json_utils.dart';

class MaintenanceLocalDataSource {
  Future<void> saveTask(MaintenanceTask task) async {
    await StorageService.save(
      AppConstants.maintenanceBox,
      task.id,
      {
        'id': task.id,
        'machineId': task.machineId,
        'tenantId': task.tenantId,
        'title': task.title,
        'description': task.description,
        'dueDate': task.dueDate.toIso8601String(),
        'status': task.status.name,
        'note': task.note,
        'completedAt': task.completedAt?.toIso8601String(),
        'isSynced': task.isSynced,
        'createdAt': task.createdAt.toIso8601String(),
      },
    );
  }

  Future<MaintenanceTask?> getTaskById(String id) async {
    try {
      final box = StorageService.maintenanceBox;
      final json = box.get(id);
      if (json == null) return null;
      
      final data = json is String 
          ? JsonUtils.safeJsonDecode(json)
          : JsonUtils.ensureStringMap(json);
      return _fromJson(data);
    } catch (e) {
      print('Error loading maintenance task $id: $e');
      return null;
    }
  }

  Future<List<MaintenanceTask>> getTasks(String tenantId, {String? machineId}) async {
    final box = StorageService.maintenanceBox;
    final tasks = <MaintenanceTask>[];
    
    for (var key in box.keys) {
      try {
        final json = box.get(key);
        if (json == null) continue;
        
        final data = json is String 
            ? JsonUtils.safeJsonDecode(json)
            : JsonUtils.ensureStringMap(json);
        if (data['tenantId'] == tenantId) {
          if (machineId == null || data['machineId'] == machineId) {
            final task = _fromJson(data);
            // Update status based on due date
            final status = _calculateStatus(task);
            if (status != task.status) {
              final updated = task.copyWith(status: status);
              tasks.add(updated);
              await saveTask(updated);
            } else {
              tasks.add(task);
            }
          }
        }
      } catch (e) {
        print('Error loading maintenance task $key: $e');
        continue;
      }
    }
    
    tasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return tasks;
  }

  TaskStatus _calculateStatus(MaintenanceTask task) {
    if (task.status == TaskStatus.done) return TaskStatus.done;
    if (DateUtils.isOverdue(task.dueDate)) return TaskStatus.overdue;
    return TaskStatus.due;
  }

  MaintenanceTask _fromJson(Map<String, dynamic> json) {
    return MaintenanceTask(
      id: json['id'] as String,
      machineId: json['machineId'] as String,
      tenantId: json['tenantId'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      dueDate: DateTime.parse(json['dueDate'] as String),
      status: TaskStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => TaskStatus.due,
      ),
      note: json['note'] as String?,
      completedAt: json['completedAt'] != null ? DateTime.parse(json['completedAt'] as String) : null,
      isSynced: json['isSynced'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }

  Future<void> deleteTask(String taskId) async {
    final box = StorageService.maintenanceBox;
    await box.delete(taskId);
  }
}
