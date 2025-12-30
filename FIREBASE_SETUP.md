# Firebase Setup Guide

This document provides instructions for setting up Firebase for the Shop Floor Lite application.

## Prerequisites

1. A Firebase account (sign up at https://console.firebase.google.com/)
2. FlutterFire CLI installed globally

## Step 1: Create Firebase Project

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project" or select an existing project
3. Follow the setup wizard:
   - Enter project name (e.g., "task-management")
   - Enable/disable Google Analytics (optional)
   - Create the project

## Step 2: Enable Authentication

1. In Firebase Console, go to **Authentication** > **Sign-in method**
2. Enable **Email/Password** authentication
3. Save changes

## Step 3: Enable Firestore Database

1. In Firebase Console, go to **Firestore Database**
2. Click "Create database"
3. Choose **Start in test mode** (for development) or **Start in production mode** (for production)
4. Select a location for your database
5. Click "Enable"

## Step 4: Configure FlutterFire

1. Install FlutterFire CLI (if not already installed):
   ```bash
   dart pub global activate flutterfire_cli
   ```

2. Configure Firebase for your Flutter project:
   ```bash
   dart pub global run flutterfire_cli:flutterfire configure
   ```

3. Follow the prompts:
   - Select your Firebase project
   - Select platforms (Android, iOS, Web, etc.)
   - The CLI will generate `lib/firebase_options.dart` automatically

## Step 5: Firestore Security Rules

**IMPORTANT**: Update your Firestore security rules in Firebase Console > Firestore Database > Rules.

### Option 1: Development/Testing Rules (Less Secure - Use for Testing Only)

For quick testing, you can use these rules (NOT recommended for production):

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Allow authenticated users to read/write their own data
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Allow authenticated users to read/write data for their tenant
    match /{document=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### Option 2: Production-Ready Rules (Recommended)

For production, use these more secure rules:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Helper function to check if user is authenticated
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Helper function to check if user owns the tenant
    function isOwner(userId) {
      return isAuthenticated() && request.auth.uid == userId;
    }
    
    // Users collection: Users can only access their own data
    match /users/{userId} {
      allow read, write: if isOwner(userId);
    }
    
    // Machines collection: Users can only access machines for their tenant
    match /machines/{machineId} {
      allow read: if isAuthenticated() && 
        (resource == null || resource.data.tenantId == request.auth.uid);
      allow create, update: if isAuthenticated() && 
        request.resource.data.tenantId == request.auth.uid;
      allow delete: if isAuthenticated() && 
        resource != null && resource.data.tenantId == request.auth.uid;
    }
    
    // Downtime events collection
    match /downtime_events/{eventId} {
      allow read: if isAuthenticated() && 
        (resource == null || resource.data.tenantId == request.auth.uid);
      allow create, update: if isAuthenticated() && 
        request.resource.data.tenantId == request.auth.uid;
      allow delete: if isAuthenticated() && 
        resource != null && resource.data.tenantId == request.auth.uid;
    }
    
    // Maintenance tasks collection
    match /maintenance_tasks/{taskId} {
      allow read: if isAuthenticated() && 
        (resource == null || resource.data.tenantId == request.auth.uid);
      allow create, update: if isAuthenticated() && 
        request.resource.data.tenantId == request.auth.uid;
      allow delete: if isAuthenticated() && 
        resource != null && resource.data.tenantId == request.auth.uid;
    }
    
    // Alerts collection
    match /alerts/{alertId} {
      allow read: if isAuthenticated() && 
        (resource == null || resource.data.tenantId == request.auth.uid);
      allow create, update: if isAuthenticated() && 
        request.resource.data.tenantId == request.auth.uid;
      allow delete: if isAuthenticated() && 
        resource != null && resource.data.tenantId == request.auth.uid;
    }
  }
}
```

**To apply the rules:**
1. Go to Firebase Console > Firestore Database > Rules
2. Paste the rules above
3. Click "Publish"
4. Wait a few seconds for rules to propagate

## Step 6: Firestore Indexes (Optional)

If you need to query with multiple filters, you may need to create composite indexes:

1. Go to Firestore Database > Indexes
2. Click "Create Index"
3. Add indexes for common queries:
   - Collection: `downtime_events`
     - Fields: `tenantId` (Ascending), `machineId` (Ascending), `startTime` (Descending)
   - Collection: `maintenance_tasks`
     - Fields: `tenantId` (Ascending), `machineId` (Ascending), `dueDate` (Ascending)
   - Collection: `alerts`
     - Fields: `tenantId` (Ascending), `status` (Ascending), `createdAt` (Descending)

## Step 7: Verify Configuration

1. Run the app:
   ```bash
   flutter run
   ```

2. Test signup/login:
   - Create a new account
   - Verify user is created in Firebase Authentication
   - Verify user data is saved in Firestore `users` collection

3. Test data operations:
   - Create machines, downtime events, maintenance tasks, alerts
   - Verify data appears in Firestore collections
   - Test offline mode (turn off internet, create data, turn on internet, verify sync)

## Troubleshooting

### Error: "DefaultFirebaseOptions not found"
- Run `dart pub global run flutterfire_cli:flutterfire configure` again
- Ensure `lib/firebase_options.dart` exists

### Error: "Permission denied" in Firestore
- Check Firestore security rules
- Ensure user is authenticated
- Verify `tenantId` matches user's tenant ID

### CORS Errors on Web
- The connectivity service has been updated to avoid CORS issues
- If you still see CORS errors, check Firebase web configuration in `firebase_options.dart`

### Data Not Syncing
- Check internet connectivity
- Verify Firestore security rules allow the operation
- Check sync queue in local storage
- Review error logs in console

## Production Considerations

1. **Security Rules**: Update Firestore rules for production (more restrictive)
2. **Indexes**: Create all necessary composite indexes before deploying
3. **Quotas**: Monitor Firebase usage and set up billing alerts
4. **Backup**: Set up automated backups for Firestore
5. **Monitoring**: Enable Firebase Performance Monitoring and Crashlytics

## Collections Structure

- `users/{userId}` - User profiles with role and tenantId
- `machines/{machineId}` - Machine data with tenantId
- `downtime_events/{eventId}` - Downtime events with tenantId
- `maintenance_tasks/{taskId}` - Maintenance tasks with tenantId
- `alerts/{alertId}` - Alerts with tenantId

All collections use `tenantId` for multi-tenancy isolation.
