import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/app_state.dart';
import 'screens/group_list_screen.dart';
import 'screens/mesh_status_screen.dart';
import 'screens/onboarding_screen.dart';
import 'services/mesh_service.dart';
import 'services/storage_service.dart';

class BLMeshApp extends StatefulWidget {
  const BLMeshApp({super.key});

  @override
  State<BLMeshApp> createState() => _BLMeshAppState();
}

class _BLMeshAppState extends State<BLMeshApp> with WidgetsBindingObserver {
  late final StorageService _storage;
  late final MeshService _mesh;
  late final AppState _appState;
  bool _meshStarted = false;

  static const _meshChannel = MethodChannel('com.blmesh/mesh_service');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _storage = StorageService();
    _mesh = MeshService(_storage);
    _appState = AppState(storage: _storage, mesh: _mesh);

    _meshChannel.setMethodCallHandler((call) async {
      if (call.method == 'onPacketReceived') {
        final raw = call.arguments as Uint8List;
        await _mesh.processRawPacket(raw);
      }
    });

    _startMesh();
  }

  Future<void> _startMesh() async {
    FlutterBluePlus.adapterState.listen((state) async {
      if (state == BluetoothAdapterState.on) {
        if (!_meshStarted) {
          try {
            await _meshChannel.invokeMethod('startService');
          } catch (_) {}
          await _mesh.start();
          _meshStarted = true;
        }
      } else {
        if (_meshStarted) {
          try {
            await _meshChannel.invokeMethod('stopService');
          } catch (_) {}
          await _mesh.stop();
          _meshStarted = false;
        }
      }
    });

    // Try starting it immediately if already on
    if (await FlutterBluePlus.adapterState.first == BluetoothAdapterState.on) {
      if (!_meshStarted) {
        try { await _meshChannel.invokeMethod('startService'); } catch (_) {}
        await _mesh.start();
        _meshStarted = true;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _mesh.onBackground();
    } else if (state == AppLifecycleState.resumed) {
      _mesh.onForeground();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mesh.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _appState,
      child: MaterialApp(
        title: 'BLMesh',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0D0D1A),
          fontFamily: 'Roboto',
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF6C63FF),
            secondary: Color(0xFF3ECFCF),
            surface: Color(0xFF1A1A2E),
          ),
        ),
        home: Consumer<AppState>(
          builder: (_, state, __) =>
              state.hasProfile ? const GroupListScreen() : const OnboardingScreen(),
        ),
        routes: {
          '/mesh_status': (_) => const MeshStatusScreen(),
        },
      ),
    );
  }
}
