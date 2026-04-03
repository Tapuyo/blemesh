
import 'package:hive_flutter/hive_flutter.dart';
import '../models/group.dart';
import '../models/message.dart';
import '../models/user_profile.dart';

class StorageService {
  static const _profileBox = 'userProfile';
  static const _groupsBox = 'groups';
  static const _messagesBox = 'messages';
  static const _seenBox = 'seenIds';
  static const _relayBox = 'relayQueue';

  static const int _maxSeenIds = 500;

  // ─── Lifecycle ─────────────────────────────────────────────────────────────

  static Future<void> init() async {
    await Hive.initFlutter();
    Hive.registerAdapter(UserProfileAdapter());
    Hive.registerAdapter(GroupAdapter());
    Hive.registerAdapter(MessageAdapter());
    await Hive.openBox<UserProfile>(_profileBox);
    await Hive.openBox<Group>(_groupsBox);
    await Hive.openBox<Message>(_messagesBox);
    await Hive.openBox<String>(_seenBox);
    await Hive.openBox<String>(_relayBox);
  }

  // ─── User Profile ───────────────────────────────────────────────────────────

  UserProfile? getUserProfile() {
    final box = Hive.box<UserProfile>(_profileBox);
    return box.isNotEmpty ? box.getAt(0) : null;
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    final box = Hive.box<UserProfile>(_profileBox);
    if (box.isEmpty) {
      await box.add(profile);
    } else {
      await box.putAt(0, profile);
    }
  }

  // ─── Groups ─────────────────────────────────────────────────────────────────

  List<Group> getGroups() {
    return Hive.box<Group>(_groupsBox).values.toList();
  }

  bool isMember(String groupId) {
    return Hive.box<Group>(_groupsBox).values.any((g) => g.groupId == groupId);
  }

  Future<void> saveGroup(Group group) async {
    final box = Hive.box<Group>(_groupsBox);
    // avoid duplicates
    if (!box.values.any((g) => g.groupId == group.groupId)) {
      await box.add(group);
    }
  }

  Future<void> deleteGroup(String groupId) async {
    final box = Hive.box<Group>(_groupsBox);
    final key = box.keys.firstWhere(
      (k) => box.get(k)?.groupId == groupId,
      orElse: () => null,
    );
    if (key != null) await box.delete(key);
  }

  // ─── Messages ───────────────────────────────────────────────────────────────

  List<Message> getGroupMessages(String groupId) {
    return Hive.box<Message>(_messagesBox)
        .values
        .where((m) => m.groupId == groupId)
        .toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
  }

  Future<void> saveMessage(Message message) async {
    final box = Hive.box<Message>(_messagesBox);
    if (!box.values.any((m) => m.id == message.id)) {
      await box.add(message);
    }
  }

  // ─── Seen IDs (deduplication) ───────────────────────────────────────────────

  bool hasSeen(String id) {
    return Hive.box<String>(_seenBox).values.contains(id);
  }

  Future<void> addSeenId(String id) async {
    final box = Hive.box<String>(_seenBox);
    if (box.length >= _maxSeenIds) {
      // evict oldest
      await box.deleteAt(0);
    }
    await box.add(id);
  }

  // ─── Relay Queue ────────────────────────────────────────────────────────────

  /// Returns all relay-queued message JSON strings.
  List<String> getRelayQueue() {
    return Hive.box<String>(_relayBox).values.toList();
  }

  Future<void> addToRelayQueue(String jsonStr) async {
    final box = Hive.box<String>(_relayBox);
    // limit queue size to prevent unbounded growth
    if (box.length > 200) await box.deleteAt(0);
    await box.add(jsonStr);
  }

  Future<void> removeFromRelayQueue(int index) async {
    final box = Hive.box<String>(_relayBox);
    if (index < box.length) await box.deleteAt(index);
  }

  Future<void> clearRelayQueue() async {
    await Hive.box<String>(_relayBox).clear();
  }
}
