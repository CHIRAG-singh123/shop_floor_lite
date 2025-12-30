# Firestore Security Rules

**Note: These rules are simplified for testing. All authenticated users can read/write all collections.**

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Helper function to check if user is authenticated
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Users collection: All authenticated users can read/write
    match /users/{userId} {
      allow read, write: if isAuthenticated();
    }
    
    // Machines collection: All authenticated users can read/write
    match /machines/{machineId} {
      allow read, write: if isAuthenticated();
    }
    
    // Reason Trees collection: All authenticated users can read/write
    match /reasonTrees/{reasonTreeId} {
      allow read, write: if isAuthenticated();
      allow delete: if false; // Prevent deletion of master data
    }
    
    // Downtime events collection: All authenticated users can read/write
    match /downtime_events/{eventId} {
      allow read, write: if isAuthenticated();
    }
    
    // Maintenance tasks collection: All authenticated users can read/write
    match /maintenance_tasks/{taskId} {
      allow read, write: if isAuthenticated();
    }
    
    // Alerts collection: All authenticated users can read/write
    match /alerts/{alertId} {
      allow read, write: if isAuthenticated();
    }
    
    // Operator alerts collection: All authenticated users can read/write
    match /operator_alerts/{alertId} {
      allow read, write: if isAuthenticated();
    }
  }
}
```
