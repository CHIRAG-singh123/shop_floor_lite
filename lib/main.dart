import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'src/core/database/storage_service.dart';
import 'src/core/router/app_router.dart';
import 'src/core/theme/app_theme.dart';
import 'src/core/providers/providers.dart';
import 'src/core/constants/app_constants.dart';
import 'src/core/firebase/firebase_service.dart';
import 'src/core/firebase/firebase_seeder.dart';
import 'dart:async';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    // Initialize Firebase
    await FirebaseService.initialize();
    debugPrint('Firebase initialized successfully');
    
    // Seed all Firebase data (supervisor, machines, reason trees)
    try {
      await FirebaseSeeder.seedAll();
    } catch (e) {
      debugPrint('Firebase seeding error: $e');
      // Continue app startup even if seeding fails
    }
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
    // Continue app startup even if Firebase fails
    // The app will show appropriate error messages when trying to use Firebase features
  }
  
  // Initialize storage
  try {
    await StorageService.init();
    debugPrint('Storage initialized successfully');
  } catch (e) {
    debugPrint('Storage initialization error: $e');
    // Continue app startup even if storage fails
  }
  
  // Seed initial data if needed
  // This will be done in repositories on first load
  
  runApp(
    const ProviderScope(
      child: ShopFloorLiteApp(),
    ),
  );
}

class ShopFloorLiteApp extends ConsumerStatefulWidget {
  const ShopFloorLiteApp({super.key});

  @override
  ConsumerState<ShopFloorLiteApp> createState() => _ShopFloorLiteAppState();
}

class _ShopFloorLiteAppState extends ConsumerState<ShopFloorLiteApp> {
  Timer? _syncTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startSyncTimer();
    });
  }

  void _startSyncTimer() {
    _syncTimer = Timer.periodic(AppConstants.syncInterval, (timer) {
      final syncEngine = ref.read(syncEngineProvider);
      syncEngine.syncQueue();
    });
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Shop Floor Lite',
      theme: AppTheme.lightTheme,
      routerConfig: appRouter,
      debugShowCheckedModeBanner: false,
    );
  }
}
