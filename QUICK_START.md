# Quick Start Guide - Firebase Setup

## 🚀 Complete Setup in 5 Steps

### Step 1: Create Firebase Project
1. Go to https://console.firebase.google.com/
2. Click "Add project"
3. Enter project name (e.g., "shop-floor-lite")
4. Disable Google Analytics (optional)
5. Click "Create project"

### Step 2: Enable Authentication
1. In Firebase Console, click "Authentication"
2. Click "Get started"
3. Go to "Sign-in method" tab
4. Enable "Email/Password"
5. Click "Save"

### Step 3: Enable Firestore
1. In Firebase Console, click "Firestore Database"
2. Click "Create database"
3. Select "Start in test mode"
4. Choose location (closest to you)
5. Click "Enable"

### Step 4: Configure FlutterFire

**Option A: Using FlutterFire CLI (Recommended)**

```bash
# Install FlutterFire CLI
dart pub global activate flutterfire_cli

# If command not found, add to PATH:
# Windows: Add C:\Users\<YourUsername>\AppData\Local\Pub\Cache\bin to PATH
# Or use full path:
C:\Users\<YourUsername>\AppData\Local\Pub\Cache\bin\flutterfire.bat configure
```

**Option B: Manual Configuration**

1. In Firebase Console, go to Project Settings (gear icon)
2. Scroll to "Your apps" section
3. Click Android icon
4. Register app with package name: `com.limelightit.shop_floor_lite`
5. Download `google-services.json`
6. Place it in `android/app/` folder

### Step 5: Test the App

```bash
# Get dependencies
flutter pub get

# Run the app
flutter run
```

## ✅ Verification Checklist

- [ ] Firebase project created
- [ ] Authentication enabled (Email/Password)
- [ ] Firestore enabled
- [ ] `flutterfire configure` run successfully
- [ ] `lib/firebase_options.dart` exists
- [ ] App runs without errors
- [ ] Can sign up with new email
- [ ] Can sign in with created account
- [ ] User appears in Firebase Console > Authentication
- [ ] User data appears in Firestore > users collection

## 🐛 Common Issues

### Issue: "flutterfire: command not found"
**Solution**: Add Pub cache to PATH or use full path:
```bash
C:\Users\<YourUsername>\AppData\Local\Pub\Cache\bin\flutterfire.bat configure
```

### Issue: "FirebaseApp not initialized"
**Solution**: 
1. Make sure `flutterfire configure` completed
2. Check `lib/firebase_options.dart` exists
3. Run `flutter clean` then `flutter pub get`

### Issue: "PlatformException"
**Solution**: 
- Android: Check `android/app/google-services.json` exists
- Verify package name matches Firebase project

### Issue: "User not found after signup"
**Solution**: 
- Check Firestore rules allow writes
- Verify Authentication is enabled
- Check Firebase Console for errors

## 📱 Next Steps

1. **Test Sign Up**: Create a new account
2. **Test Sign In**: Login with created account
3. **Verify Data**: Check Firebase Console
4. **Build APK**: `flutter build apk --release`

---

**Need Help?** Check `FIREBASE_SETUP.md` for detailed instructions.
