import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models/headscale_node.dart';
import '../models/headscale_user.dart';
import '../providers/auth_provider.dart';
import '../providers/network_provider.dart';

enum _Action { rename, tags, expire, delete, register }

class NodesScreen extends ConsumerStatefulWidget {
  const NodesScreen({super.key});

  @override
  ConsumerState<NodesScreen> createState() => _NodesScreenState();
}

class _NodesScreenState extends ConsumerState<NodesScreen> {
  final _searchController = TextEditingController();
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _search = '';
  String _status = 'all';
  int _page = 0;
  static const _pageSize = 20;

  void _refresh() {
    ref.invalidate(nodesProvider);
    ref.invalidate(usersProvider);
  }

  Future<void> _mutate(
    _Action action, {
    HeadscaleNode? node,
    List<HeadscaleUser> users = const [],
  }) async {
    final api = ref.read(headscaleApiProvider);
    final serverUrl =
        ref.read(authProvider).asData?.value.config?.serverUrl ?? '';
    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _NodeDialog(
        action: action,
        node: node,
        users: users,
        serverUrl: serverUrl,
        generateKey: api.createRegistrationKey,
        submit: (value, user) async {
          switch (action) {
            case _Action.rename:
              await api.renameNode(node!.id, value);
            case _Action.tags:
              await api.setNodeTags(node!.id, _tags(value));
            case _Action.expire:
              await api.expireNode(node!.id);
            case _Action.delete:
              await api.deleteNode(node!.id);
            case _Action.register:
              await api.registerNode(user!, value);
          }
        },
      ),
    );
    if (!mounted || changed != true) {
      return;
    }
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(switch (action) {
          _Action.register => 'Node registered.',
          _Action.delete => 'Node deleted.',
          _Action.rename => 'Node renamed.',
          _Action.tags => 'Node tags updated.',
          _Action.expire => 'Node expired.',
        }),
      ),
    );
  }

  Future<void> _details(HeadscaleNode node) async {
    final action = await showDialog<_Action>(
      context: context,
      builder: (_) => _NodeDetails(node: node),
    );
    if (!mounted || action == null) return;
    await _mutate(action, node: node);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nodes = ref.watch(nodesProvider);
    final users = ref.watch(usersProvider);
    final all = nodes.asData?.value ?? <HeadscaleNode>[];
    final userList = users.asData?.value ?? <HeadscaleUser>[];
    final total = nodes.asData?.value.length;
    final online = total == null ? null : all.where((n) => n.online).length;
    final offline = total == null || online == null ? null : total - online;
    final loading = nodes.isLoading || users.isLoading;
    final canRegister =
        !users.isLoading && !users.hasError && userList.isNotEmpty;
    final query = _search.trim().toLowerCase();
    final filtered =
        all
            .where(
              (node) =>
                  (_status == 'all' || node.online == (_status == 'online')) &&
                  [
                    node.id,
                    node.name,
                    node.givenName,
                    node.user.name,
                    ...node.ipAddresses,
                    ...node.tags,
                  ].any((value) => value.toLowerCase().contains(query)),
            )
            .toList()
          ..sort((a, b) => a.displayName.compareTo(b.displayName));
    final lastPage = filtered.isEmpty ? 0 : (filtered.length - 1) ~/ _pageSize;
    final page = _page > lastPage ? lastPage : _page;
    final visible = filtered.skip(page * _pageSize).take(_pageSize).toList();
    return LayoutBuilder(
      builder: (context, viewport) => SingleChildScrollView(
        padding: EdgeInsets.all(viewport.maxWidth < 600 ? 16 : 24),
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
                        'Nodes',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Manage devices connected to your Headscale network.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh nodes',
                  onPressed: loading ? null : _refresh,
                  icon: const Icon(LucideIcons.refreshCw),
                ),
              ],
            ),
            const SizedBox(height: 24),
            if (loading) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 16),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 600
                    ? 3
                    : constraints.maxWidth >= 320
                    ? 2
                    : 1;
                final width =
                    (constraints.maxWidth - 16 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: width,
                      child: _NodeStat(
                        'Total nodes',
                        'Registered devices',
                        total,
                        LucideIcons.monitor,
                        const Color(0xFF3B82F6),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: _NodeStat(
                        'Online nodes',
                        'Currently connected',
                        online,
                        LucideIcons.activity,
                        _onlineColor,
                      ),
                    ),
                    SizedBox(
                      width: columns == 2 ? constraints.maxWidth : width,
                      child: _NodeStat(
                        'Offline nodes',
                        'Currently disconnected',
                        offline,
                        LucideIcons.monitorOff,
                        _offlineColor,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            if (users.hasError || (!users.isLoading && userList.isEmpty)) ...[
              _NodePanel(
                child: Row(
                  children: [
                    const Icon(LucideIcons.users, color: _offlineColor),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        users.hasError
                            ? 'Unable to load users for registration.'
                            : 'Create a user before registering a device.',
                      ),
                    ),
                    if (users.hasError)
                      TextButton(
                        onPressed: loading ? null : _refresh,
                        child: const Text('Retry'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            _NodePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final heading = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Network devices',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            total == null
                                ? 'Manage registered nodes.'
                                : '$total registered nodes',
                            style: _secondary(context),
                          ),
                        ],
                      );
                      final button = FilledButton.icon(
                        onPressed: canRegister
                            ? () => _mutate(_Action.register, users: userList)
                            : null,
                        icon: const Icon(LucideIcons.plus, size: 18),
                        label: const Text('Register node'),
                      );
                      return constraints.maxWidth < 380
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                heading,
                                const SizedBox(height: 16),
                                button,
                              ],
                            )
                          : Row(
                              children: [
                                Expanded(child: heading),
                                const SizedBox(width: 12),
                                button,
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() {
                      _search = value;
                      _page = 0;
                    }),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(LucideIcons.search),
                      hintText: 'Search nodes by name, IP, user or tag...',
                      suffixIcon: _search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(LucideIcons.x),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _search = '';
                                  _page = 0;
                                });
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in <String, int?>{
                        'all': total,
                        'online': online,
                        'offline': offline,
                      }.entries)
                        ChoiceChip(
                          label: Text(
                            '${entry.key == 'all'
                                ? 'All nodes'
                                : entry.key == 'online'
                                ? 'Online'
                                : 'Offline'} · ${entry.value ?? '—'}',
                          ),
                          selected: _status == entry.key,
                          showCheckmark: false,
                          onSelected: (_) => setState(() {
                            _status = entry.key;
                            _page = 0;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (nodes.hasError)
                    _NodeEmpty(
                      icon: LucideIcons.monitorOff,
                      title: 'Unable to load nodes',
                      description: _error(nodes.error),
                      action: TextButton(
                        onPressed: loading ? null : _refresh,
                        child: const Text('Retry'),
                      ),
                    )
                  else if (nodes.isLoading && total == null)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (visible.isEmpty)
                    _NodeEmpty(
                      icon: all.isEmpty
                          ? LucideIcons.monitor
                          : LucideIcons.search,
                      title: all.isEmpty
                          ? 'No registered nodes'
                          : 'No matching nodes',
                      description: all.isEmpty
                          ? 'Register a device to get started.'
                          : 'Try another search or change the status filter.',
                      action: all.isEmpty
                          ? FilledButton(
                              onPressed: canRegister
                                  ? () => _mutate(
                                      _Action.register,
                                      users: userList,
                                    )
                                  : null,
                              child: const Text('Register node'),
                            )
                          : TextButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _search = '';
                                  _status = 'all';
                                  _page = 0;
                                });
                              },
                              child: const Text('Clear filters'),
                            ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final desktop = constraints.maxWidth >= 850;
                        return Column(
                          children: [
                            if (desktop) ...[
                              const _NodeHeader(),
                              const Divider(height: 1),
                            ],
                            for (final node in visible) ...[
                              _NodeRow(
                                node: node,
                                desktop: desktop,
                                onTap: () => _details(node),
                              ),
                              const Divider(height: 1),
                            ],
                          ],
                        );
                      },
                    ),
                  if (!nodes.hasError && total != null) ...[
                    const SizedBox(height: 16),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          visible.isEmpty
                              ? 'Showing 0 nodes'
                              : 'Showing ${page * _pageSize + 1}–${page * _pageSize + visible.length} of ${filtered.length} nodes',
                          style: _secondary(context),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Previous page',
                              onPressed: page == 0
                                  ? null
                                  : () => setState(() => _page = page - 1),
                              icon: const Icon(LucideIcons.chevronLeft),
                            ),
                            Text('${page + 1} / ${lastPage + 1}'),
                            IconButton(
                              tooltip: 'Next page',
                              onPressed: page == lastPage
                                  ? null
                                  : () => setState(() => _page = page + 1),
                              icon: const Icon(LucideIcons.chevronRight),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _onlineColor = Color(0xFF22C55E);
const _offlineColor = Color(0xFFF59E0B);
TextStyle? _secondary(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

class _NodePanel extends StatelessWidget {
  final Widget child;
  const _NodePanel({required this.child});
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: Theme.of(context).colorScheme.outline),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
}

class _NodeIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const _NodeIcon(this.icon, this.color, {this.size = 40});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Icon(icon, color: color, size: 20),
  );
}

class _NodeStat extends StatelessWidget {
  final String title, description;
  final int? value;
  final IconData icon;
  final Color color;
  const _NodeStat(
    this.title,
    this.description,
    this.value,
    this.icon,
    this.color,
  );
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _NodePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NodeIcon(icon, color),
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
            style: _secondary(context),
          ),
        ],
      ),
    );
  }
}

class _NodeStatus extends StatelessWidget {
  final bool online;
  const _NodeStatus(this.online);
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = online ? _onlineColor : _offlineColor;
    final foreground = online
        ? (theme.brightness == Brightness.dark
              ? const Color(0xFF86EFAC)
              : const Color(0xFF15803D))
        : (theme.brightness == Brightness.dark
              ? const Color(0xFFFCD34D)
              : const Color(0xFFB45309));
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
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

class _NodeTags extends StatelessWidget {
  final List<String> tags;
  final bool compact;
  const _NodeTags(this.tags, {this.compact = false});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final tag in compact ? tags.take(2) : tags)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: .06),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              tag,
              maxLines: compact ? 1 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
              style: _secondary(context),
            ),
          ),
        if (compact && tags.length > 2)
          Text('+${tags.length - 2}', style: _secondary(context)),
      ],
    );
  }
}

class _NodeHeader extends StatelessWidget {
  const _NodeHeader();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .035),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
    ),
    child: Row(
      children: [
        for (final entry in <String, int>{
          'Device': 4,
          'User': 2,
          'IP address': 3,
          'Last seen': 3,
        }.entries)
          Expanded(
            flex: entry.value,
            child: Text(entry.key, style: _secondary(context)),
          ),
        SizedBox(width: 90, child: Text('Status', style: _secondary(context))),
        const SizedBox(width: 24),
      ],
    ),
  );
}

class _NodeRow extends StatelessWidget {
  final HeadscaleNode node;
  final bool desktop;
  final VoidCallback onTap;
  const _NodeRow({
    required this.node,
    required this.desktop,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final identity = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _NodeIcon(LucideIcons.monitor, theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                node.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text('Node ID: ${node.id}', style: _secondary(context)),
              if (!desktop) ...[
                const SizedBox(height: 4),
                Text(
                  node.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _secondary(context),
                ),
                Text(node.primaryAddress, style: _secondary(context)),
                Text(
                  'Last seen: ${_date(node.lastSeen)}',
                  style: _secondary(context),
                ),
              ],
              if (node.tags.isNotEmpty) ...[
                const SizedBox(height: 6),
                _NodeTags(node.tags, compact: true),
              ],
            ],
          ),
        ),
      ],
    );
    final chevron = Icon(
      LucideIcons.chevronRight,
      size: 18,
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget cell(String text, int flex) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall,
        ),
      ),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? 12 : 4,
          vertical: 16,
        ),
        child: desktop
            ? Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: identity,
                    ),
                  ),
                  cell(node.user.name, 2),
                  cell(node.primaryAddress, 3),
                  cell(_date(node.lastSeen), 3),
                  SizedBox(
                    width: 90,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _NodeStatus(node.online),
                    ),
                  ),
                  SizedBox(width: 24, child: chevron),
                ],
              )
            : Row(
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 8),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _NodeStatus(node.online),
                      const SizedBox(height: 8),
                      chevron,
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _NodeEmpty extends StatelessWidget {
  final IconData icon;
  final String title, description;
  final Widget? action;
  const _NodeEmpty({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 32),
    child: Column(
      children: [
        _NodeIcon(
          icon,
          Theme.of(context).colorScheme.onSurfaceVariant,
          size: 48,
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(
          description,
          textAlign: TextAlign.center,
          style: _secondary(context),
        ),
        if (action != null) ...[const SizedBox(height: 16), action!],
      ],
    ),
  );
}

class _NodeDetails extends StatelessWidget {
  final HeadscaleNode node;
  const _NodeDetails({required this.node});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    Widget fields(Map<String, String> values) => LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 380
            ? (constraints.maxWidth - 16) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final entry in values.entries)
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.key, style: _secondary(context)),
                    const SizedBox(height: 6),
                    SelectableText(entry.value.isEmpty ? '—' : entry.value),
                  ],
                ),
              ),
          ],
        );
      },
    );
    return AlertDialog(
      title: const Text('Node details'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _NodeIcon(
                    LucideIcons.monitor,
                    theme.colorScheme.onSurfaceVariant,
                    size: 56,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          node.displayName,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text('Node ID: ${node.id}', style: _secondary(context)),
                        const SizedBox(height: 6),
                        _NodeStatus(node.online),
                      ],
                    ),
                  ),
                ],
              ),
              heading('Device information'),
              fields({
                'Hostname': node.name,
                'Given name': node.givenName,
                'User': node.user.name,
                'Node ID': node.id,
              }),
              heading('Network addresses'),
              if (node.ipAddresses.isEmpty)
                const Text('No IP addresses')
              else
                for (final address in node.ipAddresses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _CopyBlock(address),
                  ),
              heading('Tags'),
              if (node.tags.isEmpty)
                const Text('No tags assigned')
              else
                _NodeTags(node.tags),
              heading('Timestamps'),
              fields({
                'Created': _date(node.createdAt),
                'Last seen': _date(node.lastSeen),
                'Expiry': _date(node.expiry),
              }),
              heading('Routing information'),
              fields({
                'Approved routes': node.approvedRoutes.join('\n'),
                'Available routes': node.availableRoutes.join('\n'),
                'Subnet routes': node.subnetRoutes.join('\n'),
              }),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        for (final action in [
          _Action.rename,
          _Action.tags,
          _Action.expire,
          _Action.delete,
        ])
          OutlinedButton(
            onPressed: () => Navigator.pop(context, action),
            style: action == _Action.delete || action == _Action.expire
                ? OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  )
                : null,
            child: Text(_title(action)),
          ),
      ],
    );
  }
}

class _CopyBlock extends StatelessWidget {
  final String value;
  final VoidCallback? onCopied;
  final VoidCallback? onError;
  const _CopyBlock(this.value, {this.onCopied, this.onError});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: .04),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(LucideIcons.copy, size: 18),
            onPressed: () async {
              try {
                await Clipboard.setData(ClipboardData(text: value));
                if (!context.mounted) return;
                onCopied?.call();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard.')),
                );
              } catch (_) {
                if (!context.mounted) return;
                if (onError != null) {
                  onError!();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Unable to copy. Copy the value manually.'),
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }
}

String _date(DateTime? date) =>
    date == null ? '—' : DateFormat.yMMMd().add_jm().format(date.toLocal());
List<String> _tags(String value) =>
    value.split(RegExp(r'[,\s]+')).where((tag) => tag.isNotEmpty).toList();
String _title(_Action action) => switch (action) {
  _Action.rename => 'Rename node',
  _Action.tags => 'Edit tags',
  _Action.expire => 'Expire node',
  _Action.delete => 'Delete node',
  _Action.register => 'Register node',
};
String _error(Object? error) {
  if (error is DioException) {
    final status = error.response?.statusCode;
    return status == null
        ? 'Check your server connection.'
        : 'Request failed (HTTP $status).';
  }
  return 'Unable to complete the request. Refresh to verify the result.';
}

class _NodeDialog extends StatefulWidget {
  final _Action action;
  final HeadscaleNode? node;
  final List<HeadscaleUser> users;
  final Future<void> Function(String, String?) submit;
  final String serverUrl;
  final Future<String> Function(String) generateKey;
  const _NodeDialog({
    required this.action,
    required this.node,
    required this.users,
    required this.submit,
    required this.serverUrl,
    required this.generateKey,
  });
  @override
  State<_NodeDialog> createState() => _NodeDialogState();
}

class _NodeDialogState extends State<_NodeDialog> {
  late final TextEditingController _controller;
  String? _user, _message;
  bool _busy = false;
  bool _preauth = false;
  String _platform = 'Linux';
  String? _key;

  Future<void> _generate() async {
    if (_busy || _key != null) {
      return;
    }
    final matches = widget.users.where((user) => user.name == _user);
    final selected = matches.isEmpty ? null : matches.first;
    if (selected == null) {
      setState(() => _message = 'Select a user.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final key = await widget.generateKey(selected.id);
      if (mounted) setState(() => _key = key);
    } catch (error) {
      if (mounted) setState(() => _message = _error(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _command(String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: _CopyBlock(
      value,
      onCopied: () => setState(() => _message = null),
      onError: () => setState(
        () => _message = 'Unable to copy. Copy the command manually.',
      ),
    ),
  );

  String _quote(String value) => "'${value.replaceAll("'", "'\\''")}'";

  String get _loginCommand {
    final prefix = _platform == 'Linux' ? 'sudo tailscale up' : 'tailscale up';
    return '$prefix --login-server ${_quote(widget.serverUrl)}${_key == null ? '' : ' --authkey ${_quote(_key!)}'}';
  }

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: switch (widget.action) {
        _Action.rename => widget.node!.displayName,
        _Action.tags => widget.node!.tags.join(', '),
        _ => '',
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) {
      return;
    }
    var value = _controller.text.trim();
    if (widget.action == _Action.register) {
      final uri = Uri.tryParse(value);
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.pathSegments.isNotEmpty) {
        value = uri.pathSegments.last;
      }
    }
    String? error;
    switch (widget.action) {
      case _Action.rename:
        if (value.length > 63 ||
            !RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$').hasMatch(value)) {
          error = 'Use 1–63 lowercase letters, numbers and internal hyphens.';
        }
      case _Action.tags:
        final tags = _tags(value);
        if (tags.any(
              (tag) => !RegExp(r'^tag:[a-zA-Z0-9][a-zA-Z0-9-]*$').hasMatch(tag),
            ) ||
            tags.toSet().length != tags.length) {
          error = 'Use unique tags in the format tag:name.';
        }
      case _Action.delete:
        if (_controller.text != widget.node!.displayName) {
          error = 'Enter the exact node name to confirm.';
        }
      case _Action.register:
        if (_user == null ||
            !RegExp(r'^hskey-authreq-[A-Za-z0-9_-]+$').hasMatch(value)) {
          error = 'Select a user and enter the authentication ID.';
        }
      case _Action.expire:
        break;
    }
    if (error != null) {
      setState(() => _message = error);
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.submit(value, _user);
      if (!mounted) {
        return;
      }
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _busy = false;
        _message = _error(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final action = widget.action;
    final destructive = action == _Action.delete || action == _Action.expire;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Row(
          children: [
            _NodeIcon(
              action == _Action.register
                  ? LucideIcons.plus
                  : action == _Action.delete
                  ? LucideIcons.trash2
                  : action == _Action.expire
                  ? LucideIcons.monitorOff
                  : LucideIcons.pencil,
              destructive
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(_title(action))),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(switch (action) {
                  _Action.rename =>
                    'Change the name of ${widget.node!.displayName}.',
                  _Action.tags => 'Replace the node tags. Separate tags with commas or spaces. Leave empty to remove all tags.',
                  _Action.expire =>
                    'Expire ${widget.node!.displayName}. The device will need to authenticate again.',
                  _Action.delete =>
                    'Permanently delete ${widget.node!.displayName}. Type the node name to confirm.',
                  _Action.register =>
                    _preauth
                        ? 'Generate a pre-authentication key to connect a device to your Headscale network.'
                        : 'Connect the device to your Headscale server using Tailscale, then enter the authentication ID from its registration URL.',
                }),
                const SizedBox(height: 16),
                if (widget.node != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: Row(
                      children: [
                        _NodeIcon(
                          LucideIcons.monitor,
                          theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.node!.displayName,
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                widget.node!.primaryAddress,
                                style: _secondary(context),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (action == _Action.register) ...[
                  Text('Device platform', style: theme.textTheme.titleSmall),
                  DropdownButton<String>(
                    isExpanded: true,
                    value: _platform,
                    items: [
                      for (final platform in [
                        'Linux',
                        'Windows',
                        'macOS',
                        'Android',
                        'iOS',
                      ])
                        DropdownMenuItem(
                          value: platform,
                          child: Text(platform),
                        ),
                    ],
                    onChanged: _busy || _key != null
                        ? null
                        : (value) => setState(() {
                            _platform = value!;
                            if (_platform == 'Android' || _platform == 'iOS') {
                              _preauth = false;
                            }
                          }),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Install and connect',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 8),
                  if (_platform == 'Linux')
                    _command('curl -fsSL https://tailscale.com/install.sh | sh')
                  else
                    Text(
                      'Install Tailscale from ${_platform == 'Android'
                          ? 'Google Play'
                          : _platform == 'iOS'
                          ? 'the App Store'
                          : 'tailscale.com/download'}.',
                    ),
                  if (_platform == 'Android' || _platform == 'iOS') ...[
                    const Text(
                      'In Tailscale, choose an alternate/custom coordination server when signing in. Use this server URL:',
                    ),
                    _command(widget.serverUrl),
                  ] else ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Interactive'),
                          selected: !_preauth,
                          onSelected: _busy || _key != null
                              ? null
                              : (_) => setState(() => _preauth = false),
                        ),
                        ChoiceChip(
                          label: const Text('Pre-auth key'),
                          selected: _preauth,
                          onSelected: _busy || _key != null
                              ? null
                              : (_) => setState(() => _preauth = true),
                        ),
                      ],
                    ),
                    if (_platform == 'Windows')
                      const Text('Run the command in PowerShell.'),
                    if (!_preauth || _key != null) _command(_loginCommand),
                  ],
                  const SizedBox(height: 12),
                  if (_preauth)
                    const Text(
                      'Generate a single-use, non-ephemeral key valid for one hour. Closing this dialog does not revoke the key.',
                    )
                  else
                    const Text(
                      'Paste the authentication ID or registration URL returned by Tailscale.',
                    ),
                  const SizedBox(height: 12),
                  Text('Assign user', style: theme.textTheme.titleSmall),
                  DropdownButton<String>(
                    isExpanded: true,
                    value: _user,
                    hint: const Text('Select user'),
                    items: [
                      for (final user in widget.users)
                        DropdownMenuItem(
                          value: user.name,
                          child: Text(user.name),
                        ),
                    ],
                    onChanged: _busy || _key != null
                        ? null
                        : (value) => setState(() => _user = value),
                  ),
                  const SizedBox(height: 12),
                ],
                if (action != _Action.expire &&
                    !(action == _Action.register && _preauth))
                  TextField(
                    controller: _controller,
                    enabled: !_busy,
                    autofocus: true,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: action == _Action.tags
                          ? 'Tags'
                          : action == _Action.register
                          ? 'Authentication ID or URL'
                          : 'Node name',
                    ),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _message!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: LinearProgressIndicator(),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: Text(_key != null ? 'Close' : 'Cancel'),
          ),
          FilledButton(
            onPressed: _busy
                ? null
                : action == _Action.register && _preauth
                ? (_key == null
                      ? _generate
                      : () => Navigator.pop(context, false))
                : _submit,
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  )
                : null,
            child: Text(
              action == _Action.register && _preauth
                  ? (_key == null ? 'Generate key' : 'Done')
                  : _title(action),
            ),
          ),
        ],
      ),
    );
  }
}
