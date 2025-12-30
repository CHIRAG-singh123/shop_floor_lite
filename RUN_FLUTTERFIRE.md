# How to Run FlutterFire Configure

## ✅ Solution: Use dart pub global run

Since `flutterfire` command is not in your PATH, use this command instead:

```bash
dart pub global run flutterfire_cli:flutterfire configure
```

## Steps:

1. **Run the command**:
   ```bash
   dart pub global run flutterfire_cli:flutterfire configure
   ```

2. **Select a Firebase project**:
   - You'll see a list of your Firebase projects
   - Use arrow keys to select one
   - Press Enter

3. **Select platforms** (if prompted):
   - Select Android (press Space to select)
   - Select iOS (if needed)
   - Press Enter

4. **Wait for configuration**:
   - FlutterFire will generate `lib/firebase_options.dart`
   - This may take a minute

5. **Verify**:
   - Check that `lib/firebase_options.dart` was created
   - Run `flutter pub get`

## Alternative: Add to PATH (Optional)

If you want to use `flutterfire` directly:

1. **Find Pub cache location**:
   ```powershell
   echo $env:LOCALAPPDATA\Pub\Cache\bin
   ```

2. **Add to PATH**:
   - Open System Properties > Environment Variables
   - Add `C:\Users\<YourUsername>\AppData\Local\Pub\Cache\bin` to PATH
   - Restart terminal

3. **Then use**:
   ```bash
   flutterfire configure
   ```

## Manual Configuration (If FlutterFire doesn't work)

If you prefer to configure manually:

1. **Download google-services.json**:
   - Go to Firebase Console > Project Settings
   - Scroll to "Your apps"
   - Click Android icon
   - Register app with package: `com.limelightit.shop_floor_lite`
   - Download `google-services.json`

2. **Place file**:
   - Copy `google-services.json` to `android/app/` folder

3. **Update firebase_service.dart**:
   - The current code will work with manual config
   - No need to change anything

---

**Current Status**: Command works! Just need to select a project.
