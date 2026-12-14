import 'headscale_user.dart';

class HeadscalePreAuthKey {
  final String id, key;
  final HeadscaleUser? user;
  final bool reusable, ephemeral, used;
  final DateTime expiration, createdAt;
  final List<String> aclTags;

  HeadscalePreAuthKey.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      key = json['key'] as String,
      user = json['user'] == null
          ? null
          : HeadscaleUser.fromJson(json['user'] as Map<String, dynamic>),
      reusable = json['reusable'] as bool,
      ephemeral = json['ephemeral'] as bool,
      used = json['used'] as bool,
      expiration = DateTime.parse(json['expiration'] as String),
      createdAt = DateTime.parse(json['createdAt'] as String),
      aclTags = List<String>.unmodifiable(json['aclTags'] as List);

  String get status => !expiration.isAfter(DateTime.now())
      ? 'Expired'
      : used && !reusable
      ? 'Used'
      : 'Available';
  String get prefix => key.length > 12 ? '${key.substring(0, 12)}…' : '••••';
}
