class HeadscaleApiKey {
  final String id, prefix;
  final DateTime expiration, createdAt;
  final DateTime? lastSeen;

  HeadscaleApiKey.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      prefix = json['prefix'] as String,
      expiration = DateTime.parse(json['expiration'] as String),
      createdAt = DateTime.parse(json['createdAt'] as String),
      lastSeen = json['lastSeen'] == null
          ? null
          : DateTime.parse(json['lastSeen'] as String);

  String get status =>
      expiration.isAfter(DateTime.now()) ? 'Available' : 'Expired';
}
