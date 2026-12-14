import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models/server_config.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _serverController = TextEditingController();
  final _apiKeyController = TextEditingController();

  bool _obscureApiKey = true;
  bool _editingServer = false;

  @override
  void initState() {
    super.initState();

    final auth = ref.read(authProvider).asData?.value;

    _serverController.text = auth?.config?.serverUrl ?? '';

    _editingServer = auth?.config == null;
  }

  @override
  void dispose() {
    _serverController.dispose();
    _apiKeyController.dispose();

    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final auth = ref.read(authProvider).asData?.value;

    if (auth == null || auth.busy) return;

    final serverUrl = _serverController.text;
    final apiKey = _apiKeyController.text;
    final apiPrefix = auth.config?.apiPrefix ?? '/api/v1';

    ServerConfig config;

    try {
      config = ServerConfig(serverUrl: serverUrl, apiPrefix: apiPrefix);
    } on FormatException catch (error) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));

      return;
    }

    FocusScope.of(context).unfocus();

    if (!config.isSecure) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(
            LucideIcons.triangleAlert,
            color: Color(0xFFF59E0B),
            size: 32,
          ),
          title: const Text('Unencrypted connection'),
          content: Text(
            'You are connecting to ${config.serverUrl} '
            'without HTTPS.\n\n'
            'Your API key and network data may be '
            'intercepted by others on the network.\n\n'
            'Do you want to continue?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(true);
              },
              child: const Text('Continue'),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
    }

    await ref
        .read(authProvider.notifier)
        .login(
          serverUrl: config.serverUrl,
          apiKey: apiKey,
          apiPrefix: config.apiPrefix,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider).asData?.value;

    final themeMode =
        ref.watch(themeProvider).asData?.value ?? ThemeMode.system;

    final busy = auth?.busy ?? false;
    final hasSavedServer = auth?.config != null;

    final showServer = !hasSavedServer || _editingServer;

    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<ThemeMode>(
            tooltip: 'Appearance',
            initialValue: themeMode,
            icon: const Icon(LucideIcons.sunMoon),
            onSelected: (mode) {
              ref.read(themeProvider.notifier).setTheme(mode);
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: ThemeMode.light, child: Text('Light')),
              PopupMenuItem(value: ThemeMode.dark, child: Text('Dark')),
              PopupMenuItem(value: ThemeMode.system, child: Text('System')),
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/branding/app_icon.png',
                      width: 88,
                      height: 88,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) =>
                          const Icon(LucideIcons.network, size: 64),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'HeadDeck',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasSavedServer
                        ? 'Welcome back'
                        : 'Connect to your Headscale server',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            hasSavedServer ? 'Sign in' : 'Connect to server',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 24),

                          // Server configuration
                          if (showServer) ...[
                            Row(
                              children: [
                                const Text('Server URL'),
                                const Spacer(),
                                if (hasSavedServer)
                                  TextButton(
                                    onPressed: busy
                                        ? null
                                        : () {
                                            setState(() {
                                              _serverController.text =
                                                  auth!.config!.serverUrl;

                                              _apiKeyController.clear();

                                              _editingServer = false;
                                            });
                                          },
                                    child: const Text('Cancel'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _serverController,
                              enabled: !busy,
                              keyboardType: TextInputType.url,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                hintText: 'https://headscale.example.com',
                                prefixIcon: Icon(LucideIcons.server, size: 20),
                              ),
                              validator: (value) {
                                if (value == null || value.trim().isEmpty) {
                                  return 'Enter your server URL.';
                                }

                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                          ] else ...[
                            Row(
                              children: [
                                const Icon(LucideIcons.server, size: 16),
                                const SizedBox(width: 8),
                                const Expanded(child: Text('Saved server')),
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () {
                                          setState(() {
                                            _apiKeyController.clear();

                                            _editingServer = true;
                                          });
                                        },
                                  child: const Text('Edit'),
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.onSurface.withValues(
                                  alpha: .04,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                              child: SelectableText(
                                auth!.config!.serverUrl,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],

                          // API key
                          const Text('API key'),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _apiKeyController,
                            enabled: !busy,
                            obscureText: _obscureApiKey,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) {
                              if (!busy) _submit();
                            },
                            decoration: InputDecoration(
                              hintText: 'Enter your API key',
                              prefixIcon: const Icon(Icons.key, size: 20),
                              suffixIcon: IconButton(
                                tooltip: _obscureApiKey
                                    ? 'Show API key'
                                    : 'Hide API key',
                                icon: Icon(
                                  _obscureApiKey
                                      ? LucideIcons.eye
                                      : LucideIcons.eyeOff,
                                  size: 18,
                                ),
                                onPressed: () {
                                  setState(() {
                                    _obscureApiKey = !_obscureApiKey;
                                  });
                                },
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter your API key.';
                              }

                              return null;
                            },
                          ),

                          // Authentication errors
                          if (auth?.error != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.error.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: theme.colorScheme.error.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    LucideIcons.circleAlert,
                                    size: 18,
                                    color: theme.colorScheme.error,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      auth!.error!,
                                      style: TextStyle(
                                        color: theme.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 24),

                          FilledButton(
                            onPressed: busy ? null : _submit,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 48),
                            ),
                            child: busy
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(hasSavedServer ? 'Sign in' : 'Connect'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Open-source Headscale administration',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
