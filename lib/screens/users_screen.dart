import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models/headscale_node.dart';
import '../models/headscale_user.dart';
import '../providers/auth_provider.dart';
import '../providers/network_provider.dart';

const _onlineColor = Color(0xFF22C55E);
const _offlineColor = Color(0xFFF59E0B);

enum _UserFilter { all, withDevices, withoutDevices }

class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _searchController = TextEditingController();

  String _search = '';
  int _page = 0;
  _UserFilter _filter = _UserFilter.all;

  static const _pageSize = 20;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(usersProvider);
    ref.invalidate(nodesProvider);
  }

  void _setFilter(_UserFilter filter) {
    setState(() {
      _filter = filter;
      _page = 0;
    });
  }

  Future<void> _edit({HeadscaleUser? user, bool delete = false}) async {
    final api = ref.read(headscaleApiProvider);

    final changed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _UserMutationDialog(
        user: user,
        delete: delete,
        submit: (name) async {
          if (delete) {
            await api.deleteUser(user!.id);
          } else if (user == null) {
            await api.createUser(name);
          } else {
            await api.renameUser(user.id, name);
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
        content: Text(
          delete
              ? 'User deleted.'
              : user == null
              ? 'User created.'
              : 'User renamed.',
        ),
      ),
    );
  }

  Future<void> _details(HeadscaleUser user, List<HeadscaleNode>? nodes) async {
    final action = await showDialog<String>(
      context: context,
      builder: (_) => _UserDetailsDialog(user: user, nodes: nodes),
    );

    if (!mounted) {
      return;
    }

    if (action == 'rename') {
      await _edit(user: user);
    } else if (action == 'delete') {
      final currentNodes = ref.read(nodesProvider);

      final nodeList = currentNodes.isLoading || currentNodes.hasError
          ? null
          : currentNodes.asData?.value;

      if (nodeList == null || nodeList.any((node) => node.user.id == user.id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to delete this user. '
              'Refresh and verify registered devices.',
            ),
          ),
        );
        return;
      }

      await _edit(user: user, delete: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final users = ref.watch(usersProvider);
    final nodes = ref.watch(nodesProvider);

    final loading = users.isLoading || nodes.isLoading;

    final userList = users.asData?.value;
    final nodeList = nodes.isLoading || nodes.hasError
        ? null
        : nodes.asData?.value;

    final all = userList ?? <HeadscaleUser>[];

    // Group nodes once instead of scanning them for every user.
    final nodesByUser = <String, List<HeadscaleNode>>{};
    final onlineByUser = <String, int>{};

    if (nodeList != null) {
      for (final node in nodeList) {
        final userId = node.user.id;

        nodesByUser.putIfAbsent(userId, () => []).add(node);

        if (node.online) {
          onlineByUser.update(userId, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }

    final withDevices = nodeList == null || userList == null
        ? null
        : all.where((user) => nodesByUser.containsKey(user.id)).length;

    final withoutDevices = withDevices == null
        ? null
        : all.length - withDevices;

    // Fall back to all users when ownership data is unavailable.
    final activeFilter = nodeList == null ? _UserFilter.all : _filter;

    final query = _search.trim().toLowerCase();

    final filtered = all.where((user) {
      final matchesSearch = [
        user.name,
        user.id,
        user.email,
        user.displayName,
      ].any((value) => value.toLowerCase().contains(query));

      if (!matchesSearch) {
        return false;
      }

      final hasDevices = nodesByUser.containsKey(user.id);

      return switch (activeFilter) {
        _UserFilter.all => true,
        _UserFilter.withDevices => hasDevices,
        _UserFilter.withoutDevices => !hasDevices,
      };
    }).toList()..sort((a, b) => a.name.compareTo(b.name));

    final lastPage = filtered.isEmpty ? 0 : (filtered.length - 1) ~/ _pageSize;

    final page = _page > lastPage ? lastPage : _page;

    final visible = filtered.skip(page * _pageSize).take(_pageSize).toList();

    final firstItem = visible.isEmpty ? 0 : page * _pageSize + 1;
    final lastItem = page * _pageSize + visible.length;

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
                          'Users',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Manage users in your Headscale network.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: 'Refresh users',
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
                  const spacing = 16.0;

                  final columns = constraints.maxWidth >= 600
                      ? 3
                      : constraints.maxWidth >= 320
                      ? 2
                      : 1;

                  final width =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;

                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      SizedBox(
                        width: width,
                        child: _UserStatCard(
                          title: 'Total users',
                          description: 'Registered accounts',
                          value: userList?.length,
                          icon: LucideIcons.users,
                          color: const Color(0xFF818CF8),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _UserStatCard(
                          title: 'With devices',
                          description: 'Users owning nodes',
                          value: withDevices,
                          icon: LucideIcons.monitor,
                          color: const Color(0xFF3B82F6),
                        ),
                      ),
                      SizedBox(
                        width: columns == 2 ? constraints.maxWidth : width,
                        child: _UserStatCard(
                          title: 'Without devices',
                          description: 'No registered nodes',
                          value: withoutDevices,
                          icon: LucideIcons.user,
                          color: _offlineColor,
                        ),
                      ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),

              if (nodes.hasError) ...[
                _UsersPanel(
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.monitorOff,
                        color: _offlineColor,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Unable to load device counts. '
                          'Refresh to retrieve ownership information.',
                        ),
                      ),
                      TextButton(
                        onPressed: loading ? null : _refresh,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              _UsersPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final heading = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Network users',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              userList == null
                                  ? 'Manage registered accounts.'
                                  : '${all.length} registered '
                                        '${all.length == 1 ? 'user' : 'users'}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        );

                        final createButton = FilledButton.icon(
                          onPressed: () => _edit(),
                          icon: const Icon(LucideIcons.plus, size: 18),
                          label: const Text('Create user'),
                        );

                        if (constraints.maxWidth < 380) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              heading,
                              const SizedBox(height: 16),
                              createButton,
                            ],
                          );
                        }

                        return Row(
                          children: [
                            Expanded(child: heading),
                            const SizedBox(width: 12),
                            createButton,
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
                        prefixIcon: const Icon(LucideIcons.search, size: 20),
                        hintText: 'Search users by name, ID or email...',
                        suffixIcon: _search.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () {
                                  _searchController.clear();

                                  setState(() {
                                    _search = '';
                                    _page = 0;
                                  });
                                },
                                icon: const Icon(LucideIcons.x, size: 18),
                              ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _UserFilterChip(
                          label: 'All users',
                          count: userList?.length,
                          selected: activeFilter == _UserFilter.all,
                          onSelected: () => _setFilter(_UserFilter.all),
                        ),
                        _UserFilterChip(
                          label: 'With devices',
                          count: withDevices,
                          selected: activeFilter == _UserFilter.withDevices,
                          onSelected: nodeList == null
                              ? null
                              : () => _setFilter(_UserFilter.withDevices),
                        ),
                        _UserFilterChip(
                          label: 'Without devices',
                          count: withoutDevices,
                          selected: activeFilter == _UserFilter.withoutDevices,
                          onSelected: nodeList == null
                              ? null
                              : () => _setFilter(_UserFilter.withoutDevices),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    if (users.hasError)
                      _UsersEmptyState(
                        icon: LucideIcons.users,
                        title: 'Unable to load users',
                        description: _errorMessage(users.error),
                        action: TextButton(
                          onPressed: loading ? null : _refresh,
                          child: const Text('Try again'),
                        ),
                      )
                    else if (users.isLoading && userList == null)
                      const Padding(
                        padding: EdgeInsets.all(40),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (visible.isEmpty)
                      _UsersEmptyState(
                        icon: all.isEmpty
                            ? LucideIcons.users
                            : LucideIcons.search,
                        title: all.isEmpty
                            ? 'No registered users'
                            : 'No matching users',
                        description: all.isEmpty
                            ? 'Create a user to start registering devices.'
                            : 'Try another search or change your filters.',
                        action: all.isEmpty
                            ? FilledButton.icon(
                                onPressed: () => _edit(),
                                icon: const Icon(LucideIcons.plus, size: 18),
                                label: const Text('Create user'),
                              )
                            : TextButton(
                                onPressed: () {
                                  _searchController.clear();

                                  setState(() {
                                    _search = '';
                                    _filter = _UserFilter.all;
                                    _page = 0;
                                  });
                                },
                                child: const Text('Clear filters'),
                              ),
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final desktop = constraints.maxWidth >= 760;

                          return Column(
                            children: [
                              if (desktop) ...[
                                const _UserTableHeader(),
                                const Divider(height: 1),
                              ],
                              for (final user in visible) ...[
                                _UserRow(
                                  user: user,
                                  deviceCount: nodeList == null
                                      ? null
                                      : nodesByUser[user.id]?.length ?? 0,
                                  onlineCount: nodeList == null
                                      ? null
                                      : onlineByUser[user.id] ?? 0,
                                  desktop: desktop,
                                  onTap: () => _details(
                                    user,
                                    nodeList == null
                                        ? null
                                        : nodesByUser[user.id] ??
                                              <HeadscaleNode>[],
                                  ),
                                ),
                                const Divider(height: 1),
                              ],
                            ],
                          );
                        },
                      ),

                    if (!users.hasError && userList != null) ...[
                      const SizedBox(height: 16),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final summary = Text(
                            'Showing $firstItem–$lastItem '
                            'of ${filtered.length} users',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          );

                          final pagination = Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Previous page',
                                onPressed: page == 0
                                    ? null
                                    : () => setState(() => _page = page - 1),
                                icon: const Icon(
                                  LucideIcons.chevronLeft,
                                  size: 18,
                                ),
                              ),
                              Text(
                                '${page + 1} / ${lastPage + 1}',
                                style: theme.textTheme.bodySmall,
                              ),
                              IconButton(
                                tooltip: 'Next page',
                                onPressed: page == lastPage
                                    ? null
                                    : () => setState(() => _page = page + 1),
                                icon: const Icon(
                                  LucideIcons.chevronRight,
                                  size: 18,
                                ),
                              ),
                            ],
                          );

                          if (constraints.maxWidth < 340) {
                            return Column(children: [summary, pagination]);
                          }

                          return Row(
                            children: [
                              Expanded(child: summary),
                              pagination,
                            ],
                          );
                        },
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

class _UsersPanel extends StatelessWidget {
  final Widget child;

  const _UsersPanel({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(20), child: child),
    );
  }
}

class _UserStatCard extends StatelessWidget {
  final String title;
  final String description;
  final int? value;
  final IconData icon;
  final Color color;

  const _UserStatCard({
    required this.title,
    required this.description,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _UsersPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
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

class _UserFilterChip extends StatelessWidget {
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback? onSelected;

  const _UserFilterChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text('$label · ${count ?? '—'}'),
      selected: selected,
      showCheckmark: false,
      onSelected: onSelected == null ? null : (_) => onSelected!(),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final HeadscaleUser user;
  final double size;

  const _UserAvatar({required this.user, this.size = 42});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    const colors = [
      Color(0xFF818CF8),
      Color(0xFF3B82F6),
      Color(0xFF14B8A6),
      Color(0xFFA855F7),
      Color(0xFFF59E0B),
      Color(0xFFEC4899),
    ];

    final index =
        user.id.codeUnits.fold<int>(0, (sum, value) => sum + value) %
        colors.length;

    final color = colors[index];

    final name = user.name.trim();

    final initials = String.fromCharCodes(name.runes.take(2)).toUpperCase();

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: initials.isEmpty
          ? Icon(LucideIcons.user, color: color, size: size * 0.45)
          : Text(
              initials,
              style: theme.textTheme.titleSmall?.copyWith(
                color: color,
                fontSize: size * 0.32,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}

class _UserTableHeader extends StatelessWidget {
  const _UserTableHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final style = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('User', style: style)),
          Expanded(flex: 3, child: Text('Email', style: style)),
          Expanded(flex: 2, child: Text('Devices', style: style)),
          Expanded(flex: 2, child: Text('Created', style: style)),
          const SizedBox(width: 32),
        ],
      ),
    );
  }
}

class _UserRow extends StatelessWidget {
  final HeadscaleUser user;
  final int? deviceCount;
  final int? onlineCount;
  final bool desktop;
  final VoidCallback onTap;

  const _UserRow({
    required this.user,
    required this.deviceCount,
    required this.onlineCount,
    required this.desktop,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    final date = DateFormat.yMMMd().format(user.createdAt.toLocal());

    final identity = Row(
      children: [
        _UserAvatar(user: user),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (user.displayName.isNotEmpty &&
                  user.displayName != user.name) ...[
                const SizedBox(height: 3),
                Text(
                  user.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: secondaryStyle,
                ),
              ],
              const SizedBox(height: 4),
              Text('User ID: ${user.id}', style: secondaryStyle),
              if (!desktop) ...[
                if (user.email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: secondaryStyle,
                  ),
                ],
                const SizedBox(height: 4),
                Text(date, style: secondaryStyle),
              ],
            ],
          ),
        ),
      ],
    );

    final devices = _DeviceCount(
      total: deviceCount,
      online: onlineCount,
      alignEnd: !desktop,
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
                  Expanded(flex: 4, child: identity),
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Text(
                        user.email.isEmpty ? '—' : user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  Expanded(flex: 2, child: devices),
                  Expanded(flex: 2, child: Text(date, style: secondaryStyle)),
                  SizedBox(
                    width: 32,
                    child: Icon(
                      LucideIcons.chevronRight,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: identity),
                  const SizedBox(width: 8),
                  devices,
                  const SizedBox(width: 6),
                  Icon(
                    LucideIcons.chevronRight,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
      ),
    );
  }
}

class _DeviceCount extends StatelessWidget {
  final int? total;
  final int? online;
  final bool alignEnd;

  const _DeviceCount({
    required this.total,
    required this.online,
    this.alignEnd = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final green = theme.brightness == Brightness.dark
        ? const Color(0xFF86EFAC)
        : const Color(0xFF15803D);

    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          total == null ? '—' : '$total ${total == 1 ? 'device' : 'devices'}',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        if (total == null)
          Text('Unavailable', style: theme.textTheme.bodySmall)
        else if (total == 0)
          Text(
            'No devices',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: online != null && online! > 0
                      ? _onlineColor
                      : _offlineColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${online ?? '—'} online',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: online != null && online! > 0
                      ? green
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _UserDetailsDialog extends StatelessWidget {
  final HeadscaleUser user;
  final List<HeadscaleNode>? nodes;

  const _UserDetailsDialog({required this.user, required this.nodes});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final online = nodes?.where((node) => node.online).length;
    final canDelete = nodes != null && nodes!.isEmpty;

    final secondaryStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return AlertDialog(
      title: const Text('User details'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  _UserAvatar(user: user, size: 60),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (user.displayName.isNotEmpty &&
                            user.displayName != user.name) ...[
                          const SizedBox(height: 4),
                          Text(user.displayName, style: secondaryStyle),
                        ],
                        const SizedBox(height: 4),
                        Text('User ID: ${user.id}', style: secondaryStyle),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _DetailMetric(
                        title: 'Devices',
                        value: nodes?.length,
                      ),
                    ),
                    Expanded(
                      child: _DetailMetric(
                        title: 'Online',
                        value: online,
                        color: _onlineColor,
                      ),
                    ),
                    Expanded(
                      child: _DetailMetric(
                        title: 'Offline',
                        value: nodes == null || online == null
                            ? null
                            : nodes!.length - online,
                        color: _offlineColor,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              Text(
                'Account information',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 16),

              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 380 ? 2 : 1;

                  const spacing = 16.0;

                  final width =
                      (constraints.maxWidth - spacing * (columns - 1)) /
                      columns;

                  final fields = <String, String>{
                    'User ID': user.id,
                    'Display name': user.displayName,
                    'Email': user.email,
                    'Provider': user.provider,
                    'Provider ID': user.providerId,
                    'Created': DateFormat.yMMMd().add_jm().format(
                      user.createdAt.toLocal(),
                    ),
                  };

                  return Wrap(
                    spacing: spacing,
                    runSpacing: 20,
                    children: [
                      for (final field in fields.entries)
                        SizedBox(
                          width: width,
                          child: _DetailField(
                            label: field.key,
                            value: field.value,
                          ),
                        ),
                    ],
                  );
                },
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),

              Text(
                'Registered devices',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 12),

              if (nodes == null)
                const Text(
                  'Device information unavailable. '
                  'Refresh before deleting this user.',
                )
              else if (nodes!.isEmpty)
                const _UsersEmptyState(
                  icon: LucideIcons.monitor,
                  title: 'No registered devices',
                  description: 'This user does not own any nodes.',
                )
              else
                for (final node in nodes!) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.colorScheme.outline),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          LucideIcons.monitor,
                          size: 20,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                node.displayName,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                node.ipAddresses.join(', '),
                                style: secondaryStyle,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _DeviceStatus(online: node.online),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],

              if (!canDelete) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _offlineColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.shield,
                        color: _offlineColor,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          nodes == null
                              ? 'Deletion is disabled until device '
                                    'ownership information is available.'
                              : 'Remove or reassign registered devices '
                                    'before deleting this user.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context, 'rename'),
          icon: const Icon(LucideIcons.pencil, size: 16),
          label: const Text('Rename'),
        ),
        TextButton.icon(
          onPressed: canDelete ? () => Navigator.pop(context, 'delete') : null,
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
          icon: const Icon(LucideIcons.trash2, size: 16),
          label: const Text('Delete'),
        ),
      ],
    );
  }
}

class _DetailMetric extends StatelessWidget {
  final String title;
  final int? value;
  final Color? color;

  const _DetailMetric({required this.title, required this.value, this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        Text(
          value?.toString() ?? '—',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DetailField extends StatelessWidget {
  final String label;
  final String value;

  const _DetailField({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        SelectableText(
          value.isEmpty ? '—' : value,
          style: theme.textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _DeviceStatus extends StatelessWidget {
  final bool online;

  const _DeviceStatus({required this.online});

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

class _UsersEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  const _UsersEmptyState({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: theme.colorScheme.onSurfaceVariant),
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
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class _UserMutationDialog extends StatefulWidget {
  final HeadscaleUser? user;
  final bool delete;
  final Future<void> Function(String) submit;

  const _UserMutationDialog({
    required this.user,
    required this.delete,
    required this.submit,
  });

  @override
  State<_UserMutationDialog> createState() => _UserMutationDialogState();
}

class _UserMutationDialogState extends State<_UserMutationDialog> {
  late final TextEditingController _controller;

  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    _controller = TextEditingController(
      text: widget.delete ? '' : widget.user?.name ?? '',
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

    final name = _controller.text.trim();

    if (widget.delete) {
      if (_controller.text != widget.user!.name) {
        setState(() => _error = 'Enter the exact username to confirm.');
        return;
      }
    } else if (name.length > 63 ||
        !RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$').hasMatch(name)) {
      setState(
        () => _error =
            'Use 1–63 lowercase letters, numbers and internal hyphens.',
      );
      return;
    }

    if (!widget.delete && name == widget.user?.name) {
      Navigator.pop(context, false);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.submit(name);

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
        _error = _errorMessage(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final title = widget.delete
        ? 'Delete user'
        : widget.user == null
        ? 'Create user'
        : 'Rename user';

    final icon = widget.delete
        ? LucideIcons.trash2
        : widget.user == null
        ? LucideIcons.userPlus
        : LucideIcons.pencil;

    final color = widget.delete
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title)),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.delete
                      ? 'Permanently delete this user from '
                            'your Headscale network.'
                      : widget.user == null
                      ? 'Create a new user to register and '
                            'manage devices in your network.'
                      : 'Change the username for this account.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),

                if (widget.user != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.colorScheme.outline),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        _UserAvatar(user: widget.user!, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.user!.name,
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'User ID: ${widget.user!.id}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (widget.delete) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.error.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          LucideIcons.shield,
                          size: 18,
                          color: theme.colorScheme.error,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'This action cannot be undone. '
                            'Type the exact username to confirm.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                TextField(
                  controller: _controller,
                  autofocus: true,
                  enabled: !_busy,
                  onSubmitted: (_) => _submit(),
                  onChanged: (_) {
                    if (_error != null) {
                      setState(() => _error = null);
                    }
                  },
                  decoration: InputDecoration(
                    labelText: widget.delete ? 'Confirm username' : 'Username',
                    hintText: widget.delete
                        ? widget.user!.name
                        : 'example-user',
                    prefixIcon: const Icon(LucideIcons.user, size: 18),
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                ),

                if (!widget.delete) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Use 1–63 lowercase letters, numbers '
                    'and internal hyphens.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],

                if (_busy) ...[
                  const SizedBox(height: 16),
                  const LinearProgressIndicator(),
                ],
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
            onPressed: _busy ? null : _submit,
            style: widget.delete
                ? FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.error,
                    foregroundColor: theme.colorScheme.onError,
                  )
                : null,
            child: Text(_busy ? 'Please wait…' : title),
          ),
        ],
      ),
    );
  }
}

String _errorMessage(Object? error) {
  if (error is DioException) {
    final status = error.response?.statusCode;

    return status == null
        ? 'Check your server connection.'
        : 'Request failed (HTTP $status).';
  }

  if (error is FormatException || error is TypeError) {
    return 'Unexpected API response. Refresh to verify the result.';
  }

  return 'Unable to complete the request. Please try again.';
}
