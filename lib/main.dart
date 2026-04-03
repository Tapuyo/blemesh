import 'package:flutter/material.dart';

import 'package:permission_handler/permission_handler.dart';
import 'app.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive storage
  await StorageService.init();

  // Request BLE and location permissions
  await _requestPermissions();

  runApp(const BLMeshApp());
}

Future<void> _requestPermissions() async {
  final permissions = [
    Permission.bluetoothScan,
    Permission.bluetoothAdvertise,
    Permission.bluetoothConnect,
    Permission.locationWhenInUse,
    Permission.camera, // for QR scanning
  ];
  await permissions.request();
}
