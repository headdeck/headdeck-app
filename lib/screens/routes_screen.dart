import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models/headscale_node.dart';
import '../providers/auth_provider.dart';
import '../providers/network_provider.dart';

bool _isExit(String route) => route == '0.0.0.0/0' || route == '::/0';

List<String> _routes(HeadscaleNode node) => <String>{
  ...node.availableRoutes,
  ...node.approvedRoutes,
  ...node.subnetRoutes,
}.toList()..sort();

class RoutesScreen extends ConsumerStatefulWidget {
  const RoutesScreen({super.key});

  @override
  ConsumerState<RoutesScreen> createState() => _RoutesScreenState();
}

class _RoutesScreenState extends ConsumerState<RoutesScreen> {
  final _searchController = TextEditingController();
  String _search = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _filter = 'All';

  Future<void> _manage(HeadscaleNode node) async {
    final api = ref.read(headscaleApiProvider);
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RoutesDialog(
        node: node,
        submit: (routes) async {
          final latest = (await api.listNodes()).where((n) => n.id == node.id);
          if (latest.isEmpty) {
            throw const FormatException('Node no longer exists.');
          }
          final current = latest.first;
          if (current.approvedRoutes.toSet().length !=
                  node.approvedRoutes.toSet().length ||
              !current.approvedRoutes.toSet().containsAll(
                node.approvedRoutes,
              ) ||
              routes.any(
                (r) =>
                    !current.approvedRoutes.contains(r) &&
                    !current.availableRoutes.contains(r),
              )) {
            throw const FormatException(
              'Routes changed. Close and refresh before retrying.',
            );
          }
          await api.setApprovedRoutes(node.id, routes);
        },
      ),
    );
    if (!mounted) {
      return;
    }
    ref.invalidate(nodesProvider);
    if (changed == true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Route approvals updated.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(nodesProvider);
    final nodes = state.asData?.value ?? <HeadscaleNode>[];
    final routers = nodes.where((n) => _routes(n).isNotEmpty).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    final pendingNodes = routers
        .where(
          (n) => n.availableRoutes.any((r) => !n.approvedRoutes.contains(r)),
        )
        .length;
    final approvedNodes = routers
        .where((n) => n.approvedRoutes.isNotEmpty)
        .length;
    final exitNodes = routers.where((n) => _routes(n).any(_isExit)).length;
    final counts = {
      'All': routers.length,
      'Pending': pendingNodes,
      'Approved': approvedNodes,
      'Exit nodes': exitNodes,
    };
    final query = _search.trim().toLowerCase();
    final visible = routers.where((n) {
      final routes = _routes(n);
      final matches = [
        n.displayName,
        n.name,
        n.user.name,
        ...routes,
      ].any((v) => v.toLowerCase().contains(query));
      return matches &&
          switch (_filter) {
            'Pending' => n.availableRoutes.any(
              (r) => !n.approvedRoutes.contains(r),
            ),
            'Approved' => n.approvedRoutes.isNotEmpty,
            'Exit nodes' => routes.any(_isExit),
            _ => true,
          };
    }).toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Routes',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: state.isLoading
                    ? null
                    : () => ref.invalidate(nodesProvider),
                icon: const Icon(LucideIcons.refreshCw),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Manage subnet routes and exit nodes in your Headscale network.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 960
                  ? 4
                  : constraints.maxWidth >= 340
                  ? 2
                  : 1;
              final width =
                  (constraints.maxWidth - 12 * (columns - 1)) / columns;
              final ready = state.asData != null;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: width,
                    child: _RouteStat(
                      label: 'Routing nodes',
                      value: ready ? routers.length : null,
                      icon: Icons.device_hub,
                      tone: 0,
                      description: 'Devices with routes',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _RouteStat(
                      label: 'Approved routes',
                      value: ready
                          ? routers.fold<int>(
                              0,
                              (sum, n) => sum + n.approvedRoutes.length,
                            )
                          : null,
                      icon: Icons.check_circle_outline,
                      tone: 1,
                      description: 'Authorized routes',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _RouteStat(
                      label: 'Pending routes',
                      value: ready
                          ? routers.fold<int>(
                              0,
                              (sum, n) =>
                                  sum +
                                  n.availableRoutes
                                      .where(
                                        (r) => !n.approvedRoutes.contains(r),
                                      )
                                      .length,
                            )
                          : null,
                      icon: Icons.schedule,
                      tone: 2,
                      description: 'Awaiting approval',
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _RouteStat(
                      label: 'Exit nodes',
                      value: ready ? exitNodes : null,
                      icon: Icons.public,
                      tone: 3,
                      description: 'Default route devices',
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          _RoutePanel(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Routing devices',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    state.asData == null
                        ? 'Browse routes by device'
                        : 'Showing ${visible.length} of ${routers.length} routing devices',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _search = value),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(LucideIcons.search),
                      hintText: 'Search by node, user or route...',
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _search = '');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final filter in counts.keys)
                        ChoiceChip(
                          label: Text(
                            state.asData == null
                                ? filter
                                : '$filter · ${counts[filter]}',
                          ),
                          selected: _filter == filter,
                          onSelected: (_) => setState(() => _filter = filter),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (state.isLoading)
            const LinearProgressIndicator()
          else if (state.hasError)
            const _RoutePanel(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Unable to load routes. Refresh to retry.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          else if (visible.isEmpty)
            _RoutePanel(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(
                      Icons.device_hub,
                      size: 32,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      routers.isEmpty
                          ? 'No routes advertised or approved.'
                          : 'No matching routes found.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            for (final node in visible) ...[
              _RoutingNodeCard(node: node, onManage: () => _manage(node)),
              const SizedBox(height: 16),
            ],
        ],
      ),
    );
  }
}

class _RoutePanel extends StatelessWidget {
  final Widget child;
  const _RoutePanel({required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

Color _routeColor(BuildContext context, int tone) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  return switch (tone) {
    1 => dark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
    2 => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
    3 => dark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9),
    _ => theme.colorScheme.primary,
  };
}

class _RouteStat extends StatelessWidget {
  final String label, description;
  final int? value;
  final int tone;
  final IconData icon;
  const _RouteStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.tone,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _routeColor(context, tone);
    return _RoutePanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 22, color: color),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value?.toString() ?? '—',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutingNodeCard extends StatelessWidget {
  final HeadscaleNode node;
  final VoidCallback onManage;
  const _RoutingNodeCard({required this.node, required this.onManage});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final routes = _routes(node);
    final identity = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.device_hub, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                node.displayName,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    node.user.name,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    node.primaryAddress,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  _RouteStatus(
                    label: node.online ? 'Online' : 'Offline',
                    tone: node.online ? 1 : 2,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
    final action = OutlinedButton.icon(
      onPressed: onManage,
      icon: const Icon(Icons.tune, size: 18),
      label: const Text('Manage routes'),
    );
    return _RoutePanel(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 840;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: wide
                    ? Row(
                        children: [
                          Expanded(child: identity),
                          const SizedBox(width: 16),
                          action,
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          identity,
                          const SizedBox(height: 12),
                          action,
                        ],
                      ),
              ),
              const Divider(height: 1),
              if (wide)
                Table(
                  columnWidths: const {
                    0: FlexColumnWidth(2),
                    1: FlexColumnWidth(1.2),
                    2: FlexColumnWidth(1.5),
                    3: FlexColumnWidth(1.6),
                    4: FlexColumnWidth(1.4),
                  },
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  border: TableBorder(
                    horizontalInside: BorderSide(
                      color: theme.colorScheme.outline.withValues(alpha: 0.5),
                    ),
                  ),
                  children: [
                    TableRow(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.035,
                        ),
                      ),
                      children: [
                        for (final label in [
                          'Route',
                          'Type',
                          'Advertisement',
                          'Approval',
                          'Routing',
                        ])
                          _cell(
                            Text(
                              label,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (final route in routes)
                      TableRow(
                        children: [
                          for (final widget in _routeCells(route))
                            _cell(widget),
                        ],
                      ),
                  ],
                )
              else
                for (final route in routes) ...[
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          route,
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: _routeCells(route).skip(1).toList(),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                ],
              Container(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
                padding: const EdgeInsets.all(16),
                child: Text(
                  '${node.availableRoutes.length} advertised · ${node.approvedRoutes.length} approved · ${node.availableRoutes.where((r) => !node.approvedRoutes.contains(r)).length} pending',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _cell(Widget child) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    child: Align(alignment: Alignment.centerLeft, child: child),
  );

  List<Widget> _routeCells(String route) {
    final advertised = node.availableRoutes.contains(route);
    final approved = node.approvedRoutes.contains(route);
    final active = node.subnetRoutes.contains(route);
    return [
      SelectableText(route, style: const TextStyle(fontFamily: 'monospace')),
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(_isExit(route) ? Icons.public : Icons.lan_outlined, size: 16),
          Text(_isExit(route) ? 'Exit node' : 'Subnet'),
        ],
      ),
      _RouteStatus(
        label: advertised ? 'Advertised' : 'Not advertised',
        tone: advertised ? 1 : 0,
      ),
      _RouteStatus(
        label: approved
            ? 'Approved'
            : advertised
            ? 'Pending'
            : 'Not approved',
        tone: approved
            ? 1
            : advertised
            ? 2
            : 0,
      ),
      _RouteStatus(label: active ? 'Active' : 'Inactive', tone: active ? 1 : 0),
    ];
  }
}

class _RouteStatus extends StatelessWidget {
  final String label;
  final int tone;
  const _RouteStatus({required this.label, required this.tone});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = switch (tone) {
      1 => dark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
      2 => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
      _ => theme.colorScheme.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _RoutesDialog extends StatefulWidget {
  final HeadscaleNode node;
  final Future<void> Function(List<String>) submit;
  const _RoutesDialog({required this.node, required this.submit});

  @override
  State<_RoutesDialog> createState() => _RoutesDialogState();
}

class _RoutesDialogState extends State<_RoutesDialog> {
  late final Set<String> _selected = widget.node.approvedRoutes.toSet();
  bool _busy = false;
  String? _error;

  bool get _changed =>
      _selected.length != widget.node.approvedRoutes.toSet().length ||
      !_selected.containsAll(widget.node.approvedRoutes);

  Future<void> _save() async {
    if (_busy || !_changed) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(_selected.toList()..sort());
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error is FormatException
              ? error.message
              : error is DioException && error.response?.statusCode != null
              ? 'Request failed (HTTP ${error.response?.statusCode}). Refresh to verify the result.'
              : 'Unable to save routes. Refresh to verify the result.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: AlertDialog(
      title: const Text('Manage routes'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _RoutePanel(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.device_hub, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.node.displayName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(widget.node.user.name),
                          ],
                        ),
                      ),
                      _RouteStatus(
                        label: widget.node.online ? 'Online' : 'Offline',
                        tone: widget.node.online ? 1 : 2,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Route approvals',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                '${_selected.length} selected · ${_selected.difference(widget.node.approvedRoutes.toSet()).length} to approve · ${widget.node.approvedRoutes.toSet().difference(_selected).length} to revoke',
              ),
              const SizedBox(height: 12),
              for (final route in _routes(widget.node))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _RoutePanel(
                    child: CheckboxListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      title: Text(
                        route,
                        style: const TextStyle(fontFamily: 'monospace'),
                      ),
                      subtitle: Text(
                        '${_isExit(route) ? 'Exit node' : 'Subnet'} · ${widget.node.availableRoutes.contains(route) ? 'Advertised' : 'Not advertised'}',
                      ),
                      value: _selected.contains(route),
                      onChanged:
                          _busy ||
                              (!widget.node.availableRoutes.contains(route) &&
                                  !widget.node.approvedRoutes.contains(route))
                          ? null
                          : (checked) => setState(() {
                              if (checked == true) {
                                _selected.add(route);
                              } else {
                                _selected.remove(route);
                              }
                              _error = null;
                            }),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _routeColor(context, 2).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: _routeColor(context, 2),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Saving replaces the approved route list. Unselected routes will no longer be approved and network connectivity may be affected.',
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_busy) const LinearProgressIndicator(),
            ],
          ),
        ),
      ),
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy || !_changed ? null : _save,
          child: Text(_busy ? 'Saving...' : 'Save changes'),
        ),
      ],
    ),
  );
}
