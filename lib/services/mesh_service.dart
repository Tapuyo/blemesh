import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:battery_plus/battery_plus.dart';

import '../models/message.dart';
import 'storage_service.dart';

/// Custom service UUID that all BLMesh devices advertise.
const String kMeshServiceUuid = '6e400001-b5a3-f393-e0a9-e50e24dcca9e';

/// Characteristic UUID for sending/receiving relay packets.
const String kMeshCharUuid = '6e400002-b5a3-f393-e0a9-e50e24dcca9e';

/// Maximum bytes we write per GATT chunk (Android default MTU - 3).
const int kChunkSize = 512;

class MeshStatus {
  final int nearbyCount;
  final int relayedCount;
  final DateTime? lastRelayAt;

  const MeshStatus({
    this.nearbyCount = 0,
    this.relayedCount = 0,
    this.lastRelayAt,
  });

  MeshStatus copyWith({int? nearbyCount, int? relayedCount, DateTime? lastRelayAt}) {
    return MeshStatus(
      nearbyCount: nearbyCount ?? this.nearbyCount,
      relayedCount: relayedCount ?? this.relayedCount,
      lastRelayAt: lastRelayAt ?? this.lastRelayAt,
    );
  }
}

class MeshService {
  final StorageService _storage;
  final Battery _battery = Battery();

  // Callbacks
  void Function(Message msg)? onMessageReceived;
  void Function(MeshStatus status)? onStatusChanged;

  MeshStatus _status = const MeshStatus();
  bool _running = false;
  Timer? _scanTimer;
  Timer? _relayTimer;
  final Set<String> _connectedDevices = {};

  MeshService(this._storage);

  // ─── Start / Stop ──────────────────────────────────────────────────────────

  Future<void> start() async {
    if (_running) return;
    _running = true;
    await _startAdvertising();
    _scheduleScan();
    _scheduleRelay();
  }

  Future<void> stop() async {
    _running = false;
    _scanTimer?.cancel();
    _relayTimer?.cancel();
    try {
      await FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  // ─── Advertising ───────────────────────────────────────────────────────────

  Future<void> _startAdvertising() async {
    // flutter_blue_plus doesn't support peripheral mode directly.
    // We rely on being discoverable during GATT server setup on Android via
    // the foreground service. BLE advertising is handled natively.
    // On the Flutter side we simply ensure scan responses are enabled.
    debugPrint('[MeshService] Advertising via native foreground service');
  }

  // ─── Scanning ──────────────────────────────────────────────────────────────

  void _scheduleScan() async {
    if (!_running) return;

    final interval = await _getScanInterval();

    _scanTimer = Timer(Duration(seconds: interval), () async {
      await _doScan();
      _scheduleScan(); // reschedule
    });
  }

  Future<int> _getScanInterval() async {
    try {
      final level = await _battery.batteryLevel;
      if (level < 20) return 10; // battery saver
    } catch (_) {}
    return 3; // normal
  }

  Future<void> _doScan() async {
    if (!_running) return;
    try {
      StreamSubscription<List<ScanResult>>? subscription;
      subscription = FlutterBluePlus.scanResults.listen((results) async {
        _updateNearby(results.length);
        for (final result in results) {
          final device = result.device;
          final deviceId = device.remoteId.str;
          if (_connectedDevices.contains(deviceId)) continue;
          _connectedDevices.add(deviceId);
          await _exchangeData(device);
          _connectedDevices.remove(deviceId);
        }
      }, onError: (e) {
        debugPrint('[MeshService] ScanResults stream error: $e');
      });

      await FlutterBluePlus.startScan(
        withServices: [Guid(kMeshServiceUuid)],
        timeout: const Duration(seconds: 2),
      );

      // give the handler an extra second to finish connections
      await Future.delayed(const Duration(seconds: 1));
      await subscription.cancel();
      
    } catch (e) {
      debugPrint('[MeshService] Scan error: $e');
    }
  }

  void _updateNearby(int count) {
    _status = _status.copyWith(nearbyCount: count);
    onStatusChanged?.call(_status);
  }

  // ─── GATT Exchange ─────────────────────────────────────────────────────────

  Future<void> _exchangeData(BluetoothDevice device) async {
    try {
      await device.connect(timeout: const Duration(seconds: 5));
      final services = await device.discoverServices();

      BluetoothService? meshSvc;
      for (final svc in services) {
        if (svc.uuid == Guid(kMeshServiceUuid)) {
          meshSvc = svc;
          break;
        }
      }

      if (meshSvc == null) {
        await device.disconnect();
        return;
      }

      BluetoothCharacteristic? meshChar;
      for (final c in meshSvc.characteristics) {
        if (c.uuid == Guid(kMeshCharUuid)) {
          meshChar = c;
          break;
        }
      }

      if (meshChar == null) {
        await device.disconnect();
        return;
      }

      // Read incoming packets
      if (meshChar.properties.read) {
        final raw = await meshChar.read();
        if (raw.isNotEmpty) {
          final jsonStr = utf8.decode(raw);
          await _processPacket(jsonStr);
        }
      }

      // Subscribe to notifications for incoming pushes
      if (meshChar.properties.notify) {
        await meshChar.setNotifyValue(true);
        meshChar.onValueReceived.listen((raw) async {
          if (raw.isNotEmpty) {
            final jsonStr = utf8.decode(raw);
            await _processPacket(jsonStr);
          }
        });
      }

      // Write our relay queue to this peer
      if (meshChar.properties.write || meshChar.properties.writeWithoutResponse) {
        await _sendRelayQueue(meshChar);
      }

      await Future.delayed(const Duration(milliseconds: 200));
      await device.disconnect();
    } catch (e) {
      debugPrint('[MeshService] GATT error with ${device.remoteId}: $e');
      try {
        await device.disconnect();
      } catch (_) {}
    }
  }

  Future<void> _sendRelayQueue(BluetoothCharacteristic char) async {
    final queue = _storage.getRelayQueue();
    for (int i = 0; i < queue.length; i++) {
      final bytes = utf8.encode(queue[i]);
      // Split into MTU-safe chunks
      for (int offset = 0; offset < bytes.length; offset += kChunkSize) {
        final end = (offset + kChunkSize < bytes.length) ? offset + kChunkSize : bytes.length;
        final chunk = bytes.sublist(offset, end);
        try {
          await char.write(chunk, withoutResponse: char.properties.writeWithoutResponse);
        } catch (e) {
          debugPrint('[MeshService] Write chunk error: $e');
          break;
        }
      }
      _status = _status.copyWith(
        relayedCount: _status.relayedCount + 1,
        lastRelayAt: DateTime.now(),
      );
      onStatusChanged?.call(_status);
    }
  }

  // ─── Relay Loop ────────────────────────────────────────────────────────────

  void _scheduleRelay() {
    _relayTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      // Jitter: random 100–500 ms delay
      final jitter = Random().nextInt(400) + 100;
      await Future.delayed(Duration(milliseconds: jitter));
      // Relay happens during the next _doScan → _sendRelayQueue cycle.
      // This timer is kept as a hook for future proactive relay logic.
    });
  }

  // ─── Packet Processing ─────────────────────────────────────────────────────

  Future<void> processRawPacket(Uint8List raw) async {
    if (raw.isNotEmpty) {
      try {
        final jsonStr = utf8.decode(raw);
        await _processPacket(jsonStr);
      } catch (e) {
        debugPrint('[MeshService] Failed to decode raw packet: $e');
      }
    }
  }

  Future<void> _processPacket(String jsonStr) async {
    try {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      Message msg = Message.fromJson(map);

      // Deduplication
      if (_storage.hasSeen(msg.id)) return;
      await _storage.addSeenId(msg.id);

      // TTL check
      if (msg.ttl <= 0) return;

      // Hop logic for forwarding copy
      final forwardMsg = msg.copyWith(
        ttl: msg.ttl - 1,
        hopCount: msg.hopCount + 1,
      );

      // Check membership
      if (_storage.isMember(msg.groupId)) {
        // Store and surface in UI (original, un-altered hop count is display value)
        await _storage.saveMessage(forwardMsg);
        onMessageReceived?.call(forwardMsg);
      }
      // ALWAYS rebroadcast (blind relay) if TTL allows
      if (forwardMsg.ttl > 0) {
        await _storage.addToRelayQueue(jsonEncode(forwardMsg.toJson()));
      }
    } catch (e) {
      debugPrint('[MeshService] Malformed packet: $e');
    }
  }

  // ─── Send a new message ────────────────────────────────────────────────────

  Future<void> sendMessage(Message msg) async {
    await _storage.saveMessage(msg);
    await _storage.addSeenId(msg.id);
    await _storage.addToRelayQueue(jsonEncode(msg.toJson()));
    onMessageReceived?.call(msg);
  }

  // ─── App lifecycle ─────────────────────────────────────────────────────────

  void onBackground() {
    // Slow down scan frequency in background
    _scanTimer?.cancel();
    _scanTimer = Timer(const Duration(seconds: 30), () async {
      await _doScan();
      _scheduleScan();
    });
  }

  void onForeground() {
    _scanTimer?.cancel();
    _scheduleScan();
  }
}
