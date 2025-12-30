import 'firebase_service.dart';

class FirebaseConfigChecker {
  static bool checkInitialization() {
    return FirebaseService.isInitialized;
  }

  static String getConfigurationInstructions() {
    return '''
To enable Email/Password authentication in Firebase:

1. Go to Firebase Console: https://console.firebase.google.com/
2. Select your project: task-management-b444e
3. Navigate to Authentication > Sign-in method
4. Click on "Email/Password"
5. Enable "Email/Password" (toggle the switch)
6. Click "Save"
7. Restart the application

If you continue to see errors after enabling Email/Password:
- Verify your Firebase project is active
- Check that the API key in firebase_options.dart matches your project
- Ensure your domain is authorized in Firebase Console (for web)
''';
  }

  static String getFirebaseConsoleUrl() {
    return 'https://console.firebase.google.com/project/task-management-b444e/authentication/users';
  }
}
