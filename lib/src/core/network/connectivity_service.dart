import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:internet_connection_checker/internet_connection_checker.dart';

class ConnectivityService {
  final Connectivity _connectivity = Connectivity();
  InternetConnectionChecker? _connectionChecker;
  
  final StreamController<bool> _connectionController = StreamController<bool>.broadcast();
  Stream<bool> get connectionStream => _connectionController.stream;
  bool _isConnected = true;

  ConnectivityService() {
    // Only initialize InternetConnectionChecker on mobile platforms
    if (!kIsWeb) {
      try {
        _connectionChecker = InternetConnectionChecker();
      } catch (e) {
        // Fallback if initialization fails
        _connectionChecker = null;
      }
    }
    _init();
  }

  Future<void> _init() async {
    _connectivity.onConnectivityChanged.listen((result) async {
      await _checkConnection();
    });
    await _checkConnection();
  }

  Future<void> _checkConnection() async {
    bool hasConnection;
    
    if (kIsWeb) {
      // Web platform: Use HTTP request to check connectivity
      hasConnection = await _checkWebConnection();
    } else {
      // Mobile platform: Use InternetConnectionChecker
      if (_connectionChecker != null) {
        try {
          hasConnection = await _connectionChecker!.hasConnection;
        } catch (e) {
          // Fallback to connectivity_plus if checker fails
          hasConnection = await _checkConnectivityPlus();
        }
      } else {
        hasConnection = await _checkConnectivityPlus();
      }
    }
    
    if (_isConnected != hasConnection) {
      _isConnected = hasConnection;
      _connectionController.add(_isConnected);
    }
  }

  Future<bool> _checkWebConnection() async {
    // For web, use connectivity_plus directly to avoid CORS issues
    // The connectivity_plus package handles web connectivity properly
    return await _checkConnectivityPlus();
  }

  Future<bool> _checkConnectivityPlus() async {
    try {
      final result = await _connectivity.checkConnectivity();
      // Consider connected if we have any connectivity type
      return result != ConnectivityResult.none;
    } catch (e) {
      // Default to connected if check fails
      return true;
    }
  }

  Future<bool> isConnected() async {
    if (kIsWeb) {
      return await _checkWebConnection();
    } else {
      if (_connectionChecker != null) {
        try {
          return await _connectionChecker!.hasConnection;
        } catch (e) {
          return await _checkConnectivityPlus();
        }
      } else {
        return await _checkConnectivityPlus();
      }
    }
  }

  void dispose() {
    _connectionController.close();
  }
}
