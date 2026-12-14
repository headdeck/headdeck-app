import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_provider.dart';

class AppDestination {
  final String label;
  final String path;
  final IconData icon;

  const AppDestination({
    required this.label,
    required this.path,
    required this.icon,
  });
}

const dashboardDestination = AppDestination(
  label: 'Dashboard',
  path: '/',
  icon: LucideIcons.layoutDashboard,
);

const managementDestinations = [
  AppDestination(label: 'Users', path: '/users', icon: LucideIcons.users),
  AppDestination(label: 'Nodes', path: '/nodes', icon: LucideIcons.monitor),
  AppDestination(label: 'Routes', path: '/routes', icon: LucideIcons.route),
  AppDestination(
    label: 'Pre-auth keys',
    path: '/pre-auth-keys',
    icon: LucideIcons.keyRound,
  ),
  AppDestination(label: 'API keys', path: '/api-keys', icon: LucideIcons.key),
  AppDestination(label: 'Policy', path: '/policy', icon: LucideIcons.shield),
];

const settingsDestination = AppDestination(
  label: 'Settings',
  path: '/settings',
  icon: LucideIcons.settings,
);

class AppSidebar extends ConsumerWidget {
  final String location;
  final VoidCallback? onNavigate;

  const AppSidebar({super.key, required this.location, this.onNavigate});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider).asData?.value;
    final busy = auth?.busy ?? false;

    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const Icon(LucideIcons.network, size: 28),
                  const SizedBox(width: 12),
                  Text(
                    'HeadDeck',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  _section(context, 'Overview'),
                  _destination(context, dashboardDestination),
                  const SizedBox(height: 20),
                  _section(context, 'Management'),
                  for (final destination in managementDestinations)
                    _destination(context, destination),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _destination(context, settingsDestination),
                  if (auth?.deviceAuthEnabled == true)
                    _item(
                      context,
                      label: 'Lock',
                      icon: LucideIcons.lock,
                      onTap: busy
                          ? null
                          : () {
                              onNavigate?.call();
                              ref.read(authProvider.notifier).lock();
                            },
                    ),
                  _item(
                    context,
                    label: 'Sign out',
                    icon: LucideIcons.logOut,
                    onTap: busy
                        ? null
                        : () {
                            onNavigate?.call();
                            ref.read(authProvider.notifier).logout();
                          },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String label) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _destination(BuildContext context, AppDestination destination) {
    final selected = destination.path == '/'
        ? location == '/'
        : location == destination.path ||
              location.startsWith('${destination.path}/');

    return _item(
      context,
      label: destination.label,
      icon: destination.icon,
      selected: selected,
      onTap: () {
        context.go(destination.path);
        onNavigate?.call();
      },
    );
  }

  Widget _item(
    BuildContext context, {
    required String label,
    required IconData icon,
    required VoidCallback? onTap,
    bool selected = false,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected
            ? colors.onSurface.withValues(alpha: 0.08)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? colors.onSurface : colors.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: selected
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: onTap == null
                          ? colors.onSurface.withValues(alpha: 0.38)
                          : colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
