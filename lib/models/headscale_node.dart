import 'headscale_user.dart';

// Matches the web application's NodeSummary projection.
class HeadscaleNode {
  final String id, name, givenName;
  final HeadscaleUser user;
  final List<String> ipAddresses,
      tags,
      approvedRoutes,
      availableRoutes,
      subnetRoutes;
  final bool online;
  final DateTime createdAt;
  final DateTime? lastSeen, expiry;

  const HeadscaleNode({
    required this.id,
    required this.name,
    required this.givenName,
    required this.user,
    required this.ipAddresses,
    required this.tags,
    required this.approvedRoutes,
    required this.availableRoutes,
    required this.subnetRoutes,
    required this.online,
    required this.createdAt,
    required this.lastSeen,
    required this.expiry,
  });

  factory HeadscaleNode.fromJson(Map<String, dynamic> json) => HeadscaleNode(
    id: json['id'] as String,
    name: json['name'] as String,
    givenName: json['givenName'] as String,
    user: HeadscaleUser.fromJson(json['user'] as Map<String, dynamic>),
    ipAddresses: List<String>.unmodifiable(json['ipAddresses'] as List),
    tags: List<String>.unmodifiable(json['tags'] as List),
    approvedRoutes: List<String>.unmodifiable(json['approvedRoutes'] as List),
    availableRoutes: List<String>.unmodifiable(json['availableRoutes'] as List),
    subnetRoutes: List<String>.unmodifiable(json['subnetRoutes'] as List),
    online: json['online'] as bool,
    createdAt: DateTime.parse(json['createdAt'] as String),
    lastSeen: json['lastSeen'] == null
        ? null
        : DateTime.parse(json['lastSeen'] as String),
    expiry: json['expiry'] == null
        ? null
        : DateTime.parse(json['expiry'] as String),
  );

  String get displayName => givenName.isEmpty ? name : givenName;
  String get primaryAddress => ipAddresses.firstWhere(
    (address) => address.contains('.'),
    orElse: () => ipAddresses.isEmpty ? '—' : ipAddresses.first,
  );
}
