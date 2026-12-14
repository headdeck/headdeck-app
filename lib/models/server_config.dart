class ServerConfig {
  final String serverUrl;
  final String apiPrefix;

  const ServerConfig._({required this.serverUrl, required this.apiPrefix});

  factory ServerConfig({
    required String serverUrl,
    String apiPrefix = '/api/v1',
  }) {
    final uri = Uri.tryParse(serverUrl.trim());

    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException('Enter a valid HTTP or HTTPS server URL.');
    }

    final prefix = apiPrefix.trim();

    if (!RegExp(r'^(/[a-zA-Z0-9_-]+)+$').hasMatch(prefix)) {
      throw const FormatException('Invalid API prefix.');
    }

    return ServerConfig._(
      serverUrl: uri.toString().replaceFirst(RegExp(r'/+$'), ''),
      apiPrefix: prefix,
    );
  }

  String get apiUrl => '$serverUrl$apiPrefix';

  bool get isSecure => Uri.parse(serverUrl).scheme == 'https';
}
