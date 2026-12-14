import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/network_provider.dart';

const _onlineColor = Color(0xFF22C55E);
const _offlineColor = Color(0xFFF59E0B);

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    final users = ref.watch(usersProvider);
    final nodes = ref.watch(nodesProvider);

    final userList = users.asData?.value;
    final nodeList = nodes.asData?.value;

    final total = nodeList?.length;
    final online = nodeList?.where((node) => node.online).length;
    final offline = total == null || online == null ? null : total - online;

    final recent = nodeList?.toList();
    recent?.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    final loading = users.isLoading || nodes.isLoading;

    void refresh() {
      ref.invalidate(usersProvider);
      ref.invalidate(nodesProvider);
    }

    return LayoutBuilder(
      builder: (context, viewport) {
        final compact = viewport.maxWidth < 600;

        return SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dashboard',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Overview of your Headscale network.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: 'Refresh dashboard',
                    onPressed: loading ? null : refresh,
                    icon: const Icon(LucideIcons.refreshCw),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              if (loading) ...[
                const LinearProgressIndicator(),
                const SizedBox(height: 16),
              ],
              if (users.hasError || nodes.hasError) ...[
                _Panel(
                  child: Row(
                    children: [
                      Icon(
                        LucideIcons.activity,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Unable to load network information. '
                          '${_message(users.error ?? nodes.error)}',
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                      TextButton(
                        onPressed: loading ? null : refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              _ResponsiveGrid(
                desktopColumns: 4,
                desktopBreakpoint: 900,
                mobileBreakpoint: 300,
                children: [
                  _StatCard(
                    title: 'Total users',
                    description: 'Registered users',
                    value: userList?.length,
                    icon: LucideIcons.users,
                    color: const Color(0xFF818CF8),
                  ),
                  _StatCard(
                    title: 'Total nodes',
                    description: 'Registered devices',
                    value: total,
                    icon: LucideIcons.monitor,
                    color: const Color(0xFF3B82F6),
                  ),
                  _StatCard(
                    title: 'Online nodes',
                    description: 'Currently connected',
                    value: online,
                    icon: LucideIcons.activity,
                    color: _onlineColor,
                  ),
                  _StatCard(
                    title: 'Offline nodes',
                    description: 'Currently disconnected',
                    value: offline,
                    icon: LucideIcons.monitorOff,
                    color: _offlineColor,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final connectivity = _ConnectivityCard(
                    total: total,
                    online: online,
                    offline: offline,
                  );

                  const actions = _QuickActionsCard();

                  if (constraints.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: connectivity),
                        const SizedBox(width: 16),
                        const Expanded(child: actions),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      connectivity,
                      const SizedBox(height: 16),
                      actions,
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SectionHeading(
                            title: 'Recently registered nodes',
                            description:
                                'Latest five devices added to your network.',
                          ),
                        ),
                        if (!compact)
                          TextButton(
                            onPressed: () => context.go('/nodes'),
                            child: const Text('View all nodes'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    if (recent == null)
                      _EmptyState(
                        icon: LucideIcons.monitor,
                        title: nodes.isLoading
                            ? 'Loading nodes…'
                            : 'Node information unavailable',
                        description: nodes.isLoading
                            ? 'Retrieving network information.'
                            : 'Refresh the dashboard to try again.',
                      )
                    else if (recent.isEmpty)
                      const _EmptyState(
                        icon: LucideIcons.monitor,
                        title: 'No registered nodes',
                        description:
                            'Newly registered devices will appear here.',
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final desktop = constraints.maxWidth >= 650;

                          return Column(
                            children: [
                              if (desktop) ...[
                                const _NodeTableHeader(),
                                const Divider(height: 24),
                              ],
                              for (final node in recent.take(5)) ...[
                                _RecentNodeRow(
                                  name: node.displayName,
                                  username: node.user.name,
                                  address: node.primaryAddress,
                                  createdAt: node.createdAt,
                                  online: node.online,
                                  desktop: desktop,
                                ),
                                const Divider(height: 24),
                              ],
                            ],
                          );
                        },
                      ),
                    if (compact) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => context.go('/nodes'),
                          child: const Text('View all nodes'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ResponsiveGrid extends StatelessWidget {
  final int desktopColumns;
  final double desktopBreakpoint;
  final double mobileBreakpoint;
  final List<Widget> children;

  const _ResponsiveGrid({
    required this.desktopColumns,
    required this.desktopBreakpoint,
    required this.mobileBreakpoint,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 16.0;

        final columns = constraints.maxWidth >= desktopBreakpoint
            ? desktopColumns
            : constraints.maxWidth >= mobileBreakpoint
            ? 2
            : 1;

        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children) SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  final Widget child;

  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: child,
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String description;

  const _SectionHeading({required this.title, required this.description});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _IconTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const _IconTile({required this.icon, required this.color, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final int? value;

  const _StatCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconTile(icon: icon, color: color),
          const SizedBox(height: 16),
          Text(
            title,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value == null ? '—' : NumberFormat.decimalPattern().format(value),
            style: theme.textTheme.headlineLarge?.copyWith(
              fontWeight: FontWeight.w600,
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectivityCard extends StatelessWidget {
  final int? total;
  final int? online;
  final int? offline;

  const _ConnectivityCard({
    required this.total,
    required this.online,
    required this.offline,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final hasNodes = total != null && total! > 0 && online != null;
    final ratio = hasNodes ? online! / total! : 0.0;

    final percentage = hasNodes ? '${(ratio * 100).round()}%' : '—';

    final chart = SizedBox(
      width: 148,
      height: 148,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: ratio,
              strokeWidth: 13,
              color: _onlineColor,
              backgroundColor: hasNodes
                  ? _offlineColor.withValues(alpha: 0.85)
                  : theme.colorScheme.outline.withValues(alpha: 0.25),
              strokeCap: StrokeCap.butt,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                percentage,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Online',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final legend = Column(
      children: [
        _ConnectivityLegend(
          label: 'Online',
          value: online,
          color: _onlineColor,
        ),
        const SizedBox(height: 16),
        _ConnectivityLegend(
          label: 'Offline',
          value: offline,
          color: _offlineColor,
        ),
        const Divider(height: 28),
        Row(
          children: [
            Text('Total nodes', style: theme.textTheme.bodyMedium),
            const Spacer(),
            Text(
              total?.toString() ?? '—',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );

    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeading(
            title: 'Node connectivity',
            description: 'Current connection status of your devices.',
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 320) {
                return Column(
                  children: [chart, const SizedBox(height: 24), legend],
                );
              }

              return Row(
                children: [
                  chart,
                  const SizedBox(width: 24),
                  Expanded(child: legend),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  LucideIcons.activity,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    total == null
                        ? 'Network information unavailable.'
                        : total == 0
                        ? 'No devices registered yet.'
                        : '$online of $total registered devices are online.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConnectivityLegend extends StatelessWidget {
  final String label;
  final int? value;
  final Color color;

  const _ConnectivityLegend({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(
          value?.toString() ?? '—',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _QuickActionsCard extends StatelessWidget {
  const _QuickActionsCard();

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SectionHeading(
            title: 'Quick actions',
            description: 'Quickly access network management tools.',
          ),
          const SizedBox(height: 20),
          _QuickAction(
            title: 'Manage users',
            description: 'View and manage network users',
            icon: LucideIcons.users,
            route: '/users',
          ),
          const SizedBox(height: 10),
          _QuickAction(
            title: 'Manage nodes',
            description: 'Manage registered devices',
            icon: LucideIcons.monitor,
            route: '/nodes',
          ),
          const SizedBox(height: 10),
          _QuickAction(
            title: 'Pre-auth keys',
            description: 'Manage device registration keys',
            icon: LucideIcons.keyRound,
            route: '/preauth-keys',
          ),
          const SizedBox(height: 10),
          _QuickAction(
            title: 'Edit policy',
            description: 'Configure network access rules',
            icon: LucideIcons.shield,
            route: '/policy',
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final String route;

  const _QuickAction({
    required this.title,
    required this.description,
    required this.icon,
    required this.route,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(route),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _IconTile(
                icon: icon,
                color: theme.colorScheme.onSurfaceVariant,
                size: 36,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NodeTableHeader extends StatelessWidget {
  const _NodeTableHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final style = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    );

    return Row(
      children: [
        Expanded(flex: 4, child: Text('Device', style: style)),
        Expanded(flex: 2, child: Text('User', style: style)),
        Expanded(flex: 2, child: Text('Registered', style: style)),
        SizedBox(width: 92, child: Text('Status', style: style)),
      ],
    );
  }
}

class _RecentNodeRow extends StatelessWidget {
  final String name;
  final String username;
  final String address;
  final DateTime createdAt;
  final bool online;
  final bool desktop;

  const _RecentNodeRow({
    required this.name,
    required this.username,
    required this.address,
    required this.createdAt,
    required this.online,
    required this.desktop,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final date = DateFormat.yMMMd().format(createdAt.toUtc());

    final device = Row(
      children: [
        _IconTile(
          icon: LucideIcons.monitor,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                address,
                style: secondaryStyle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (!desktop) ...[
                const SizedBox(height: 4),
                Text(
                  username,
                  style: secondaryStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(date, style: secondaryStyle),
              ],
            ],
          ),
        ),
      ],
    );

    final status = _NodeStatus(online: online);

    if (desktop) {
      return Row(
        children: [
          Expanded(flex: 4, child: device),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(
                username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
          Expanded(flex: 2, child: Text(date, style: secondaryStyle)),
          SizedBox(
            width: 92,
            child: Align(alignment: Alignment.centerLeft, child: status),
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: device),
        const SizedBox(width: 8),
        status,
      ],
    );
  }
}

class _NodeStatus extends StatelessWidget {
  final bool online;

  const _NodeStatus({required this.online});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = online ? _onlineColor : _offlineColor;

    final foreground = online
        ? theme.brightness == Brightness.dark
              ? const Color(0xFF86EFAC)
              : const Color(0xFF15803D)
        : theme.brightness == Brightness.dark
        ? const Color(0xFFFCD34D)
        : const Color(0xFFB45309);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            online ? 'Online' : 'Offline',
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          _IconTile(
            icon: icon,
            color: theme.colorScheme.onSurfaceVariant,
            size: 48,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

String _message(Object? error) {
  if (error is FormatException || error is TypeError) {
    return 'Unexpected API response.';
  }

  if (error is DioException) {
    final status = error.response?.statusCode;

    if (status != null) {
      return 'HTTP $status.';
    }

    return 'Check your server connection.';
  }

  return 'Please try again.';
}
