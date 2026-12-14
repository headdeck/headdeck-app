import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_provider.dart';

class StartupScreen extends ConsumerStatefulWidget {
  const StartupScreen({super.key});

  @override
  ConsumerState<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends ConsumerState<StartupScreen> {
  void _restoreAutomatically(AuthState? session) {
    if (session == null ||
        session.status != AuthStatus.locked ||
        session.deviceAuthEnabled ||
        session.busy ||
        session.error != null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final current = ref.read(authProvider).asData?.value;

      if (current?.deviceAuthEnabled == false) {
        ref.read(authProvider.notifier).restoreSession();
      }
    });
  }

  @override
  void initState() {
    super.initState();

    _restoreAutomatically(ref.read(authProvider).asData?.value);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (previous, next) {
      _restoreAutomatically(next.asData?.value);
    });

    final auth = ref.watch(authProvider);
    final session = auth.asData?.value;
    final theme = Theme.of(context);

    final busy = session?.busy ?? false;
    final locked = session?.status == AuthStatus.locked;
    final requiresAuth = session?.deviceAuthEnabled ?? false;

    final showUnlock = locked && requiresAuth && !busy;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(
              MediaQuery.sizeOf(context).width < 600 ? 16 : 24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 32),

                  if (auth.hasError) ...[
                    const Text(
                      'Unable to load saved configuration.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        ref.invalidate(authProvider);
                      },
                      child: const Text('Retry'),
                    ),
                  ] else if (showUnlock) ...[
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(
                            alpha: .10,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Icon(
                          LucideIcons.fingerprint,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Unlock HeadDeck',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Authenticate using your device to continue.',
                      textAlign: TextAlign.center,
                    ),
                    if (session?.error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        session!.error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        ref.read(authProvider.notifier).restoreSession();
                      },
                      child: const Text('Unlock'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        ref.read(authProvider.notifier).logout();
                      },
                      child: const Text('Use another API key'),
                    ),
                  ] else if (session?.error != null && !busy) ...[
                    Text(
                      session!.error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: () {
                        ref.read(authProvider.notifier).restoreSession();
                      },
                      child: const Text('Retry connection'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        ref.read(authProvider.notifier).logout();
                      },
                      child: const Text('Use another API key'),
                    ),
                  ] else ...[
                    const Center(
                      child: SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      requiresAuth
                          ? 'Unlocking HeadDeck…'
                          : auth.isLoading
                          ? 'Starting HeadDeck…'
                          : 'Connecting to your Headscale server…',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
