import 'package:hive/hive.dart';

part 'message.g.dart';

@HiveType(typeId: 2)
class Message extends HiveObject {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String groupId;

  @HiveField(2)
  final String senderId;

  @HiveField(3)
  String senderNickname;

  @HiveField(4)
  final int timestamp; // unix ms

  @HiveField(5)
  int ttl;

  @HiveField(6)
  int hopCount;

  @HiveField(7)
  String content;

  /// 'text' | 'join' | 'leave' | 'relay'
  @HiveField(8)
  String type;

  Message({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.senderNickname,
    required this.timestamp,
    this.ttl = 10,
    this.hopCount = 0,
    required this.content,
    this.type = 'text',
  });

  Message copyWith({int? ttl, int? hopCount}) => Message(
        id: id,
        groupId: groupId,
        senderId: senderId,
        senderNickname: senderNickname,
        timestamp: timestamp,
        ttl: ttl ?? this.ttl,
        hopCount: hopCount ?? this.hopCount,
        content: content,
        type: type,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'senderId': senderId,
        'senderNickname': senderNickname,
        'timestamp': timestamp,
        'ttl': ttl,
        'hopCount': hopCount,
        'content': content,
        'type': type,
      };

  factory Message.fromJson(Map<String, dynamic> json) => Message(
        id: json['id'] as String,
        groupId: json['groupId'] as String,
        senderId: json['senderId'] as String,
        senderNickname: (json['senderNickname'] as String?) ?? 'Unknown',
        timestamp: (json['timestamp'] as num).toInt(),
        ttl: (json['ttl'] as num).toInt(),
        hopCount: (json['hopCount'] as num).toInt(),
        content: json['content'] as String,
        type: (json['type'] as String?) ?? 'text',
      );
}
