import 'package:dio/dio.dart';

import '../models/server_config.dart';
import '../models/headscale_api_key.dart';
import '../models/headscale_user.dart';
import '../models/headscale_node.dart';
import '../models/headscale_preauth_key.dart';

class HeadscaleApi {
  final Dio _dio;
  final String _apiKey;

  HeadscaleApi({
    required ServerConfig config,
    required String apiKey,
    void Function()? onUnauthorized,
  }) : _apiKey = apiKey,
       _dio = Dio(
         BaseOptions(
           baseUrl: config.apiUrl,
           connectTimeout: const Duration(seconds: 10),
           receiveTimeout: const Duration(seconds: 30),
           sendTimeout: const Duration(seconds: 15),
           followRedirects: false,
           headers: {
             'Authorization': 'Bearer $apiKey',
             'Accept': 'application/json',
             'Content-Type': 'application/json',
           },
         ),
       ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onError: (error, handler) {
          if (error.response?.statusCode == 401) {
            onUnauthorized?.call();
          }

          handler.next(error);
        },
      ),
    );
  }

  Future<void> validateCredentials() async {
    final response = await _dio.get('/user');
    final data = response.data;

    if (data is! Map<String, dynamic> || data['users'] is! List) {
      throw const FormatException('Invalid Headscale API response.');
    }
  }

  Future<List<HeadscaleUser>> listUsers() =>
      _list('/user', 'users', HeadscaleUser.fromJson);

  Future<List<HeadscaleNode>> listNodes() =>
      _list('/node', 'nodes', HeadscaleNode.fromJson);

  Future<List<T>> _list<T>(
    String path,
    String key,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final response = await _dio.get(path);
    final data = response.data;
    if (data is! Map<String, dynamic> || data[key] is! List) {
      throw FormatException('Invalid Headscale $key response.');
    }
    try {
      return List<T>.unmodifiable(
        (data[key] as List).map((item) => parse(item as Map<String, dynamic>)),
      );
    } on TypeError {
      throw FormatException('Invalid Headscale $key response.');
    }
  }

  Future<HeadscaleUser> createUser(String name) async {
    final response = await _dio.post('/user', data: {'name': name});
    return _parseUser(response.data);
  }

  Future<HeadscaleUser> renameUser(String id, String newName) async {
    final response = await _dio.post(
      '/user/${Uri.encodeComponent(id)}/rename/${Uri.encodeComponent(newName)}',
    );
    return _parseUser(response.data);
  }

  Future<void> deleteUser(String id) async {
    await _dio.delete('/user/${Uri.encodeComponent(id)}');
  }

  HeadscaleUser _parseUser(dynamic data) {
    if (data is! Map<String, dynamic> ||
        data['user'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid Headscale user response.');
    }
    return HeadscaleUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<void> renameNode(String id, String name) async {
    await _dio.post(
      '/node/${Uri.encodeComponent(id)}/rename/${Uri.encodeComponent(name)}',
    );
  }

  Future<void> expireNode(String id) async {
    await _dio.post(
      '/node/${Uri.encodeComponent(id)}/expire',
      data: <String, dynamic>{},
    );
  }

  Future<void> setNodeTags(String id, List<String> tags) async {
    await _dio.post(
      '/node/${Uri.encodeComponent(id)}/tags',
      data: {'tags': tags},
    );
  }

  Future<void> deleteNode(String id) async {
    await _dio.delete('/node/${Uri.encodeComponent(id)}');
  }

  Future<void> registerNode(String user, String authId) async {
    await _dio.post('/auth/register', data: {'user': user, 'authId': authId});
  }

  Future<String> createRegistrationKey(String userId) async {
    final response = await _dio.post(
      '/preauthkey',
      data: {
        'user': userId,
        'reusable': false,
        'ephemeral': false,
        'expiration': DateTime.now()
            .toUtc()
            .add(const Duration(hours: 1))
            .toIso8601String(),
        'aclTags': <String>[],
      },
    );
    final data = response.data;
    if (data is! Map<String, dynamic> ||
        data['preAuthKey'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid pre-auth key response.');
    }
    final key = data['preAuthKey']['key'];
    if (key is! String || key.isEmpty) {
      throw const FormatException('Missing pre-auth key.');
    }
    return key;
  }

  Future<List<HeadscalePreAuthKey>> listPreAuthKeys() =>
      _list('/preauthkey', 'preAuthKeys', HeadscalePreAuthKey.fromJson);

  Future<HeadscalePreAuthKey> createPreAuthKey({
    required String userId,
    required bool reusable,
    required bool ephemeral,
    required DateTime expiration,
    required List<String> aclTags,
  }) async {
    final response = await _dio.post(
      '/preauthkey',
      data: {
        'user': userId,
        'reusable': reusable,
        'ephemeral': ephemeral,
        'expiration': expiration.toUtc().toIso8601String(),
        'aclTags': aclTags,
      },
    );
    final data = response.data;
    if (data is! Map<String, dynamic> ||
        data['preAuthKey'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid pre-auth key response.');
    }
    return HeadscalePreAuthKey.fromJson(
      data['preAuthKey'] as Map<String, dynamic>,
    );
  }

  Future<void> expirePreAuthKey(String id) async {
    await _dio.post('/preauthkey/expire', data: {'id': id});
  }

  Future<void> deletePreAuthKey(String id) async {
    await _dio.delete('/preauthkey', queryParameters: {'id': id});
  }

  Future<void> setApprovedRoutes(String id, List<String> routes) async {
    await _dio.post(
      '/node/${Uri.encodeComponent(id)}/approve_routes',
      data: {'routes': routes},
    );
  }

  void close() {
    _dio.close(force: true);
  }

  Future<List<HeadscaleApiKey>> listApiKeys() =>
      _list('/apikey', 'apiKeys', HeadscaleApiKey.fromJson);

  bool isCurrentApiKey(String prefix) =>
      prefix.startsWith('hskey-api-') &&
      prefix.endsWith('-***') &&
      _apiKey.startsWith(prefix.substring(0, prefix.length - 3));

  bool get canIdentifyCurrentApiKey => _apiKey.startsWith('hskey-api-');

  Future<String> createApiKey(DateTime expiration) async {
    final response = await _dio.post(
      '/apikey',
      data: {'expiration': expiration.toUtc().toIso8601String()},
    );
    final data = response.data;
    if (data is! Map<String, dynamic> ||
        data['apiKey'] is! String ||
        (data['apiKey'] as String).isEmpty) {
      throw const FormatException('Invalid API key response.');
    }
    return data['apiKey'] as String;
  }

  Future<void> _assertOtherApiKey(String prefix) async {
    final keys = await listApiKeys();
    if (!canIdentifyCurrentApiKey ||
        !keys.any((k) => isCurrentApiKey(k.prefix)) ||
        !keys.any((k) => k.prefix == prefix) ||
        isCurrentApiKey(prefix)) {
      throw StateError('Cannot safely modify this API key.');
    }
  }

  Future<void> expireApiKey(String prefix) async {
    await _assertOtherApiKey(prefix);
    await _dio.post('/apikey/expire', data: {'prefix': prefix});
  }

  Future<void> deleteApiKey(String prefix) async {
    await _assertOtherApiKey(prefix);
    await _dio.delete('/apikey/${Uri.encodeComponent(prefix)}');
  }

  Future<String> getPolicy() async {
    final response = await _dio.get('/policy');
    return _parsePolicy(response.data);
  }

  Future<String> setPolicy(String policy) async {
    final response = await _dio.put('/policy', data: {'policy': policy});
    return _parsePolicy(response.data);
  }

  String _parsePolicy(dynamic data) {
    if (data is! Map<String, dynamic> || data['policy'] is! String) {
      throw const FormatException('Invalid policy response.');
    }
    return data['policy'] as String;
  }
}
