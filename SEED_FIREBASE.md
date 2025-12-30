# How to Seed Firebase

## Automatic Seeding

The Firebase seeder runs **automatically** when you start the app. The supervisor account will be created on first launch.

## Manual Seeding Commands

### Option 1: Run the Flutter App (Recommended)

The seeding happens automatically when the app starts:

```bash
# Navigate to project directory
cd d:\Assignment_by_Limelight\shop_floor_lite

# Run the app (seeding happens automatically)
flutter run
```

**What happens:**
1. Firebase initializes
2. Seeder checks if supervisor exists
3. Creates supervisor account if needed
4. Prints success message in console

### Option 2: Check Console Logs

After running the app, check the console for these messages:

```
✅ Demo supervisor seeded successfully!
📧 Email: supervisor@demo.com
🔑 Password: Supervisor@123
```

### Option 3: Verify in Firebase Console

1. Go to: https://console.firebase.google.com/
2. Select project: `task-management-b444e`
3. Check **Authentication** → **Users** tab
   - Should see: `supervisor@demo.com`
4. Check **Firestore Database** → `users` collection
   - Should see document with:
     - `email`: "supervisor@demo.com"
     - `role`: "supervisor"
     - `tenantId`: "demo-tenant-shared-id"

## Troubleshooting

### Error: "operation-not-allowed"

**Solution:**
1. Go to Firebase Console
2. Navigate to **Authentication** → **Sign-in method**
3. Click on **Email/Password**
4. Enable it and click **Save**
5. Restart the app

### Error: "invalid-credential"

This means the supervisor account doesn't exist yet. The seeder should create it automatically. If it doesn't:

1. Check console logs for seeding errors
2. Make sure Email/Password authentication is enabled
3. Check Firestore security rules allow writes
4. Restart the app

### Verify Seeding Worked

After running the app, you should see in console:

```
🌱 Starting Firebase seeder for demo supervisor...
👤 Creating Firebase Auth user...
✅ Created demo supervisor Auth user
💾 Saving user data to Firestore...
✅ User data saved to Firestore
🎉 Demo supervisor seeded successfully!
```

## Demo Credentials

- **Email**: `supervisor@demo.com`
- **Password**: `Supervisor@123`
- **Role**: Supervisor

## Notes

- Seeding is **idempotent** - safe to run multiple times
- Won't create duplicates if supervisor already exists
- Seeding happens in background - app continues even if it fails
- Check console logs for detailed seeding status
