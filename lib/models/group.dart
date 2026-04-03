import 'package:hive/hive.dart';

part 'group.g.dart';

@HiveType(typeId: 1)
class Group extends HiveObject {
  @HiveField(0)
  final String groupId;

  @HiveField(1)
  String groupName;

  @HiveField(2)
  final int createdAt; // unix ms

  Group({required this.groupId, required this.groupName, required this.createdAt});

  Map<String, dynamic> toJson() => {
        'groupId': groupId,
        'groupName': groupName,
        'createdAt': createdAt,
      };

  factory Group.fromJson(Map<String, dynamic> json) => Group(
        groupId: json['groupId'] as String,
        groupName: json['groupName'] as String,
        createdAt: (json['createdAt'] as num).toInt(),
      );
}
