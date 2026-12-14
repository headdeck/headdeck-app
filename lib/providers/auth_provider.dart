import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/server_config.dart';
import '../services/headscale_api.dart';
import '../services/local_auth_service.dart';

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

final headscaleApiProvider = Provider<HeadscaleApi>((ref) {
  final auth = ref.watch(authProvider).asData?.value;

  if (auth?.status != AuthStatus.authenticated) {
    throw StateError('Not authenticated.');
  }

  return ref.read(authProvider.notifier).api;
});

enum AuthStatus { unauthenticated, locked, authenticated }

class AuthState {
  final AuthStatus status;
  final ServerConfig? config;
  final String? error;
  final bool busy;
  final bool deviceAuthEnabled;
  final bool deviceAuthSupported;

  const AuthState({
    this.status = AuthStatus.unauthenticated,
    this.config,
    this.error,
    this.busy = false,
    this.deviceAuthEnabled = false,
    this.deviceAuthSupported = false,
  });

  AuthState copyWith({
    AuthStatus? status,
    ServerConfig? config,
    String? error,
    bool clearError = false,
    bool? busy,
    bool? deviceAuthEnabled,
    bool? deviceAuthSupported,
  }) {
    return AuthState(
      status: status ?? this.status,
      config: config ?? this.config,
      error: clearError ? null : error ?? this.error,
      busy: busy ?? this.busy,
      deviceAuthEnabled: deviceAuthEnabled ?? this.deviceAuthEnabled,
      deviceAuthSupported: deviceAuthSupported ?? this.deviceAuthSupported,
    );
  }
}

class AuthNotifier extends AsyncNotifier<AuthState> {
  static const _sessionKey = 'headdeck_session';
  static const _serverKey = 'headdeck_server_url';
  static const _prefixKey = 'headdeck_api_prefix';
  static const _deviceAuthKey = 'headdeck_device_auth';

  final _storage = const FlutterSecureStorage();
  final _preferences = SharedPreferencesAsync();
  final _localAuth = LocalAuthService();

  HeadscaleApi? _api;

  HeadscaleApi get api {
    final client = _api;

    if (client == null) {
      throw StateError('Not authenticated.');
    }

    return client;
  }

  @override
  Future<AuthState> build() async {
    ref.onDispose(() {
      _api?.close();
      _api = null;
    });

    final serverUrl = await _preferences.getString(_serverKey);

    final prefix = await _preferences.getString(_prefixKey);

    final deviceAuthEnabled =
        await _preferences.getBool(_deviceAuthKey) ?? false;

    final deviceAuthSupported = await _localAuth.isSupported();

    ServerConfig? config;

    if (serverUrl != null) {
      config = ServerConfig(
        serverUrl: serverUrl,
        apiPrefix: prefix ?? '/api/v1',
      );
    }

    final hasSession = await _storage.containsKey(key: _sessionKey);

    return AuthState(
      config: config,
      status: hasSession ? AuthStatus.locked : AuthStatus.unauthenticated,
      deviceAuthEnabled: deviceAuthEnabled,
      deviceAuthSupported: deviceAuthSupported,
    );
  }

  Future<void> login({
    required String serverUrl,
    required String apiKey,
    String apiPrefix = '/api/v1',
  }) async {
    final previous = state.asData?.value;

    if (previous == null ||
        previous.busy ||
        previous.status == AuthStatus.authenticated) {
      return;
    }

    state = AsyncData(previous.copyWith(busy: true, clearError: true));

    HeadscaleApi? client;

    try {
      final config = ServerConfig(serverUrl: serverUrl, apiPrefix: apiPrefix);

      final key = apiKey.trim();

      if (key.isEmpty || RegExp(r'\s').hasMatch(key)) {
        throw const FormatException('Enter a valid API key.');
      }

      client = _createApi(config: config, apiKey: key);

      await client.validateCredentials();

      await _preferences.setString(_serverKey, config.serverUrl);

      await _preferences.setString(_prefixKey, config.apiPrefix);

      await _storage.write(
        key: _sessionKey,
        value: jsonEncode({
          'serverUrl': config.serverUrl,
          'apiPrefix': config.apiPrefix,
          'apiKey': key,
        }),
      );

      _api?.close();
      _api = client;

      state = AsyncData(
        previous.copyWith(
          status: AuthStatus.authenticated,
          config: config,
          busy: false,
          clearError: true,
        ),
      );
    } catch (error) {
      client?.close();

      state = AsyncData(
        previous.copyWith(busy: false, error: _errorMessage(error)),
      );
    }
  }

  Future<void> restoreSession() async {
    final previous = state.asData?.value;

    if (previous == null ||
        previous.busy ||
        previous.status != AuthStatus.locked) {
      return;
    }

    state = AsyncData(previous.copyWith(busy: true, clearError: true));

    HeadscaleApi? client;
    ServerConfig? config = previous.config;

    try {
      // Authenticate before retrieving the stored API key.
      if (previous.deviceAuthEnabled) {
        final authenticated = await _localAuth.authenticate();

        if (!authenticated) {
          state = AsyncData(
            previous.copyWith(
              busy: false,
              error: 'Device authentication was unsuccessful.',
            ),
          );
          return;
        }
      }

      final saved = await _storage.read(key: _sessionKey);

      if (saved == null) {
        state = AsyncData(
          previous.copyWith(
            status: AuthStatus.unauthenticated,
            busy: false,
            clearError: true,
          ),
        );
        return;
      }

      final data = jsonDecode(saved);

      if (data is! Map<String, dynamic> ||
          data['serverUrl'] is! String ||
          data['apiPrefix'] is! String ||
          data['apiKey'] is! String) {
        throw const FormatException('Invalid saved session.');
      }

      config = ServerConfig(
        serverUrl: data['serverUrl'] as String,
        apiPrefix: data['apiPrefix'] as String,
      );

      client = _createApi(config: config, apiKey: data['apiKey'] as String);

      await client.validateCredentials();

      _api?.close();
      _api = client;

      state = AsyncData(
        previous.copyWith(
          status: AuthStatus.authenticated,
          config: config,
          busy: false,
          clearError: true,
        ),
      );
    } catch (error) {
      client?.close();

      final invalidCredentials =
          error is DioException && error.response?.statusCode == 401;

      if (invalidCredentials) {
        try {
          await _storage.delete(key: _sessionKey);
        } catch (_) {
          state = AsyncData(
            previous.copyWith(
              busy: false,
              error: 'Unable to remove invalid credentials.',
            ),
          );
          return;
        }

        state = AsyncData(
          previous.copyWith(
            status: AuthStatus.unauthenticated,
            config: config,
            busy: false,
            error: 'Your API key is no longer valid.',
          ),
        );

        return;
      }

      state = AsyncData(
        previous.copyWith(
          config: config,
          busy: false,
          error: _errorMessage(error),
        ),
      );
    }
  }

  Future<bool> setDeviceAuthEnabled(bool enabled) async {
    final previous = state.asData?.value;

    if (previous == null ||
        previous.busy ||
        previous.status != AuthStatus.authenticated) {
      return false;
    }

    if (previous.deviceAuthEnabled == enabled) {
      return true;
    }

    if (enabled && !previous.deviceAuthSupported) {
      return false;
    }

    state = AsyncData(previous.copyWith(busy: true, clearError: true));

    try {
      // Verify device authentication before changing
      // the application's security preference.
      final authenticated = await _localAuth.authenticate();

      if (state.asData?.value.status != AuthStatus.authenticated) {
        return false;
      }

      if (!authenticated) {
        state = AsyncData(previous.copyWith(busy: false));

        return false;
      }

      await _preferences.setBool(_deviceAuthKey, enabled);

      if (state.asData?.value.status != AuthStatus.authenticated) {
        return false;
      }

      state = AsyncData(
        previous.copyWith(
          deviceAuthEnabled: enabled,
          busy: false,
          clearError: true,
        ),
      );

      return true;
    } catch (_) {
      if (state.asData?.value.status != AuthStatus.authenticated) {
        return false;
      }

      state = AsyncData(
        previous.copyWith(
          busy: false,
          error: 'Unable to update security preferences.',
        ),
      );

      return false;
    }
  }

  void lock() {
    final previous = state.asData?.value;

    if (previous == null ||
        previous.busy ||
        !previous.deviceAuthEnabled ||
        previous.status != AuthStatus.authenticated) {
      return;
    }

    _api?.close();
    _api = null;

    state = AsyncData(
      previous.copyWith(status: AuthStatus.locked, clearError: true),
    );
  }

  Future<void> logout() async {
    final previous = state.asData?.value;

    if (previous == null || previous.busy) {
      return;
    }

    state = AsyncData(previous.copyWith(busy: true, clearError: true));

    _api?.close();
    _api = null;

    try {
      await _storage.delete(key: _sessionKey);

      state = AsyncData(
        previous.copyWith(
          status: AuthStatus.unauthenticated,
          busy: false,
          clearError: true,
        ),
      );
    } catch (_) {
      state = AsyncData(
        previous.copyWith(
          status: AuthStatus.locked,
          busy: false,
          error: 'Unable to remove saved credentials.',
        ),
      );
    }
  }

  String _errorMessage(Object error) {
    if (error is FormatException) {
      return error.message;
    }

    if (error is DioException) {
      final status = error.response?.statusCode;

      if (status == 401) {
        return 'Invalid or expired API key.';
      }

      if (status == 403) {
        return 'Access denied by the server.';
      }

      if (status == 404) {
        return 'Headscale API endpoint not found.';
      }

      if (status != null && status >= 300 && status < 400) {
        return 'Server redirects are not allowed.';
      }

      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return 'Connection timed out. Please try again.';

        case DioExceptionType.badCertificate:
          return 'Server certificate verification failed.';

        case DioExceptionType.connectionError:
          return 'Unable to connect to the server.';

        default:
          return 'Headscale request failed.';
      }
    }

    return 'Unable to complete authentication.';
  }

  Future<void> _invalidateSession(HeadscaleApi source) async {
    final previous = state.asData?.value;

    if (previous == null ||
        previous.status != AuthStatus.authenticated ||
        !identical(_api, source)) {
      return;
    }

    // Detach the invalid client immediately.
    _api = null;

    state = AsyncData(
      previous.copyWith(
        status: AuthStatus.locked,
        busy: true,
        clearError: true,
      ),
    );

    source.close();

    try {
      await _storage.delete(key: _sessionKey);

      state = AsyncData(
        previous.copyWith(
          status: AuthStatus.unauthenticated,
          busy: false,
          error: 'Your API key has expired or is no longer valid.',
        ),
      );
    } catch (_) {
      state = AsyncData(
        previous.copyWith(
          status: AuthStatus.locked,
          busy: false,
          error: 'Unable to remove invalid credentials.',
        ),
      );
    }
  }

  HeadscaleApi _createApi({
    required ServerConfig config,
    required String apiKey,
  }) {
    late final HeadscaleApi client;

    client = HeadscaleApi(
      config: config,
      apiKey: apiKey,
      onUnauthorized: () {
        unawaited(_invalidateSession(client));
      },
    );

    return client;
  }
}
