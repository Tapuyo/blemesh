import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../models/group.dart';
import '../models/message.dart';
import '../models/user_profile.dart';
import '../services/mesh_service.dart';
import '../services/storage_service.dart';

class AppState extends ChangeNotifier {
  final StorageService storage;
  final MeshService mesh;

  UserProfile? _currentUser;
  List<Group> _groups = [];
  final Map<String, List<Message>> _messages = {};
  MeshStatus _meshStatus = const MeshStatus();

  AppState({required this.storage, required this.mesh}) {
    _init();
  }

  UserProfile? get currentUser => _currentUser;
  List<Group> get groups => List.unmodifiable(_groups);
  MeshStatus get meshStatus => _meshStatus;

  List<Message> messagesFor(String groupId) =>
      List.unmodifiable(_messages[groupId] ?? []);

  bool get hasProfile => _currentUser != null;

  // ─── Init ──────────────────────────────────────────────────────────────────

  void _init() {
    _currentUser = storage.getUserProfile();
    _groups = storage.getGroups();
    for (final g in _groups) {
      _messages[g.groupId] = storage.getGroupMessages(g.groupId);
    }

    mesh.onMessageReceived = _onMessageReceived;
    mesh.onStatusChanged = _onStatusChanged;

    _ensurePublicGroup();
  }

  Future<void> _ensurePublicGroup() async {
    const publicId = '00000000-0000-0000-0000-000000000000';
    if (!storage.isMember(publicId)) {
      final g = Group(
        groupId: publicId,
        groupName: 'Global Public Chat',
        createdAt: 0,
      );
      await storage.saveGroup(g);
      _groups = storage.getGroups();
      _messages[publicId] = storage.getGroupMessages(publicId);
      notifyListeners();
    }
  }

  // ─── User ──────────────────────────────────────────────────────────────────

  Future<void> setupUser(String nickname) async {
    final uuid = const Uuid().v4();
    final profile = UserProfile(userId: uuid, nickname: nickname);
    await storage.saveUserProfile(profile);
    _currentUser = profile;
    notifyListeners();
  }

  // ─── Groups ────────────────────────────────────────────────────────────────

  Future<Group> createGroup(String name) async {
    final g = Group(
      groupId: const Uuid().v4(),
      groupName: name,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    await storage.saveGroup(g);
    _groups = storage.getGroups();
    _messages[g.groupId] = [];

    // Announce join via mesh
    if (_currentUser != null) {
      final joinMsg = Message(
        id: const Uuid().v4(),
        groupId: g.groupId,
        senderId: _currentUser!.userId,
        senderNickname: _currentUser!.nickname,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        content: '${_currentUser!.nickname} created the group',
        type: 'join',
      );
      await mesh.sendMessage(joinMsg);
    }

    notifyListeners();
    return g;
  }

  Future<bool> joinGroup(String groupId, String groupName) async {
    if (storage.isMember(groupId)) return false;
    final g = Group(
      groupId: groupId,
      groupName: groupName,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    await storage.saveGroup(g);
    _groups = storage.getGroups();
    _messages[groupId] = storage.getGroupMessages(groupId);

    // Announce join
    if (_currentUser != null) {
      final joinMsg = Message(
        id: const Uuid().v4(),
        groupId: groupId,
        senderId: _currentUser!.userId,
        senderNickname: _currentUser!.nickname,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        content: '${_currentUser!.nickname} joined the group',
        type: 'join',
      );
      await mesh.sendMessage(joinMsg);
    }

    notifyListeners();
    return true;
  }

  Future<void> leaveGroup(String groupId) async {
    if (_currentUser != null) {
      final leaveMsg = Message(
        id: const Uuid().v4(),
        groupId: groupId,
        senderId: _currentUser!.userId,
        senderNickname: _currentUser!.nickname,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        content: '${_currentUser!.nickname} left the group',
        type: 'leave',
      );
      await mesh.sendMessage(leaveMsg);
    }
    await storage.deleteGroup(groupId);
    _groups = storage.getGroups();
    _messages.remove(groupId);
    notifyListeners();
  }

  // ─── Messaging ─────────────────────────────────────────────────────────────

  Future<void> sendMessage(String groupId, String content) async {
    if (_currentUser == null) return;
    final msg = Message(
      id: const Uuid().v4(),
      groupId: groupId,
      senderId: _currentUser!.userId,
      senderNickname: _currentUser!.nickname,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      content: content,
      type: 'text',
    );
    await mesh.sendMessage(msg);
    _messages.putIfAbsent(groupId, () => []).add(msg);
    notifyListeners();
  }

  // ─── Callbacks ─────────────────────────────────────────────────────────────

  void _onMessageReceived(Message msg) {
    final list = _messages.putIfAbsent(msg.groupId, () => []);
    // avoid duplicates in UI
    if (!list.any((m) => m.id == msg.id)) {
      list.add(msg);
      list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    notifyListeners();
  }

  void _onStatusChanged(MeshStatus s) {
    _meshStatus = s;
    notifyListeners();
  }
}
