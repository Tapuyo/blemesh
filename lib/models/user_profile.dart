import 'package:hive/hive.dart';

part 'user_profile.g.dart';

@HiveType(typeId: 0)
class UserProfile extends HiveObject {
  @HiveField(0)
  final String userId;

  @HiveField(1)
  String nickname;

  UserProfile({required this.userId, required this.nickname});

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'nickname': nickname,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        userId: json['userId'] as String,
        nickname: json['nickname'] as String,
      );
}
