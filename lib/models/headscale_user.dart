class HeadscaleUser {
  final String id,
      name,
      displayName,
      email,
      providerId,
      provider,
      profilePicUrl;
  final DateTime createdAt;

  const HeadscaleUser({
    required this.id,
    required this.name,
    required this.displayName,
    required this.email,
    required this.providerId,
    required this.provider,
    required this.profilePicUrl,
    required this.createdAt,
  });

  factory HeadscaleUser.fromJson(Map<String, dynamic> json) => HeadscaleUser(
    id: json['id'] as String,
    name: json['name'] as String,
    displayName: json['displayName'] as String,
    email: json['email'] as String,
    providerId: json['providerId'] as String,
    provider: json['provider'] as String,
    profilePicUrl: json['profilePicUrl'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
  );
}
