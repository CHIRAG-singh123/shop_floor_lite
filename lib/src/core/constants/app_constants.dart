class AppConstants {
  // API Configuration
  static const String baseUrl = 'https://api.shopfloorlite.com';
  static const String mockApiUrl = 'https://jsonplaceholder.typicode.com';
  
  // Storage Keys
  static const String authTokenKey = 'auth_token';
  static const String mockJWTKey = 'mock_jwt_token'; // Challenge requirement: persist mock JWT string
  static const String userEmailKey = 'user_email';
  static const String userRoleKey = 'user_role';
  static const String tenantIdKey = 'tenant_id';
  static const String hasSelectedRoleKey = 'has_selected_role'; // Track if user has selected role on first login
  
  // Database Names
  static const String machinesBox = 'machines_box';
  static const String downtimeBox = 'downtime_box';
  static const String maintenanceBox = 'maintenance_box';
  static const String alertsBox = 'alerts_box';
  static const String operatorAlertsBox = 'operator_alerts_box';
  static const String syncQueueBox = 'sync_queue_box';
  
  // Image Settings
  static const int maxImageSizeKB = 200;
  static const int imageQuality = 85;
  
  // Sync Settings
  static const int maxRetryCount = 3;
  static const Duration syncInterval = Duration(seconds: 30);
  
  // Seed Data
  static const List<Map<String, dynamic>> seedMachines = [
    {"id": "M-101", "name": "Cutter 1", "type": "cutter"},
    {"id": "M-102", "name": "Roller A", "type": "roller"},
    {"id": "M-103", "name": "Packing West", "type": "packer"}
  ];
  
  static const List<Map<String, dynamic>> seedReasonTree = [
    {
      "code": "POWER",
      "label": "Power",
      "children": [
        {"code": "GRID", "label": "Grid"},
        {"code": "INTERNAL", "label": "Internal"}
      ]
    },
    {
      "code": "CHANGEOVER",
      "label": "Changeover",
      "children": [
        {"code": "TOOLING", "label": "Tooling"}
      ]
    }
  ];
}
