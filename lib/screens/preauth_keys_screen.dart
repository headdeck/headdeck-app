import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models/headscale_preauth_key.dart';
import '../models/headscale_user.dart';
import '../providers/auth_provider.dart';
import '../providers/network_provider.dart';

class PreAuthKeysScreen extends ConsumerStatefulWidget {
  const PreAuthKeysScreen({super.key});
  @override
  ConsumerState<PreAuthKeysScreen> createState() => _PreAuthKeysScreenState();
}

class _PreAuthKeysScreenState extends ConsumerState<PreAuthKeysScreen> {
  String search = '', filter = 'All';
  bool busy = false;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> create() async {
    if (busy) return;
    final api = ref.read(headscaleApiProvider);
    final users = ref.read(usersProvider).asData?.value ?? [];
    final key = await showDialog<HeadscalePreAuthKey>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateDialog(
        users: users,
        submit: (user, reusable, ephemeral, hours, tags) =>
            api.createPreAuthKey(
              userId: user,
              reusable: reusable,
              ephemeral: ephemeral,
              expiration: DateTime.now().add(Duration(hours: hours)),
              aclTags: tags,
            ),
      ),
    );
    if (!mounted) {
      return;
    }
    ref.invalidate(preAuthKeysProvider);
    if (key == null) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pre-auth key created'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.check_circle_outline,
                  size: 40,
                  color: Colors.green,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Copy this key and store it securely. Anyone with this key may be able to register a device.',
                ),
                const SizedBox(height: 12),
                _Panel(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      key.key,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: key.key));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Key copied.')));
              }
            },
            child: const Text('Copy key'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Future<void> manage(HeadscalePreAuthKey key, bool delete) async {
    final api = ref.read(headscaleApiProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(delete ? 'Delete key?' : 'Expire key?'),
        content: Text(
          '${key.prefix}\n\n${delete ? 'This permanently removes the key.' : 'This prevents future registrations using the key.'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(delete ? 'Delete' : 'Expire'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) {
      return;
    }
    setState(() => busy = true);
    try {
      if (delete) {
        await api.deletePreAuthKey(key.id);
      } else {
        await api.expirePreAuthKey(key.id);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(delete ? 'Key deleted.' : 'Key expired.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to update key. Refresh and retry.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(preAuthKeysProvider);
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(preAuthKeysProvider);
    final users = ref.watch(usersProvider);
    final keys = state.asData?.value ?? <HeadscalePreAuthKey>[];
    final visible =
        keys
            .where(
              (k) =>
                  (filter == 'All' || k.status == filter) &&
                  [k.prefix, k.user?.name ?? '', k.id, ...k.aclTags].any(
                    (v) =>
                        v.toLowerCase().contains(search.trim().toLowerCase()),
                  ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final action = FilledButton.icon(
      onPressed:
          busy ||
              users.isLoading ||
              users.hasError ||
              users.asData?.value.isNotEmpty != true
          ? null
          : create,
      icon: const Icon(Icons.add, size: 18),
      label: const Text('Create key'),
    );
    final counts = {
      for (final f in ['Available', 'Used', 'Expired'])
        f: keys.where((k) => k.status == f).length,
    };
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pre-auth keys',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Refresh',
                onPressed: busy || state.isLoading
                    ? null
                    : () {
                        ref.invalidate(preAuthKeysProvider);
                        ref.invalidate(usersProvider);
                      },
                icon: const Icon(LucideIcons.refreshCw),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Manage registration keys for your Headscale network.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth >= 960
                  ? 4
                  : c.maxWidth >= 360
                  ? 2
                  : 1;
              final width = (c.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final stat in [
                    (
                      'Total keys',
                      keys.length,
                      Icons.key,
                      const Color(0xFF3B82F6),
                      'Generated keys',
                    ),
                    (
                      'Available',
                      counts['Available']!,
                      Icons.check_circle_outline,
                      const Color(0xFF22C55E),
                      'Ready to register',
                    ),
                    (
                      'Used',
                      counts['Used']!,
                      Icons.done_all,
                      const Color(0xFF8B5CF6),
                      'Consumed keys',
                    ),
                    (
                      'Expired',
                      counts['Expired']!,
                      Icons.schedule,
                      const Color(0xFFF59E0B),
                      'No longer valid',
                    ),
                  ])
                    SizedBox(
                      width: width,
                      child: _KeyStat(
                        label: stat.$1,
                        value: state.asData == null ? null : stat.$2,
                        icon: stat.$3,
                        color: stat.$4,
                        description: stat.$5,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          _Panel(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, c) {
                      final heading = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Registration keys',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.asData == null
                                ? 'Manage device registration'
                                : '${keys.length} pre-authentication keys',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      );
                      return c.maxWidth >= 420
                          ? Row(
                              children: [
                                Expanded(child: heading),
                                const SizedBox(width: 12),
                                action,
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                heading,
                                const SizedBox(height: 12),
                                action,
                              ],
                            );
                    },
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => search = v),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(LucideIcons.search),
                      hintText: 'Search by user, key prefix or tag...',
                      suffixIcon: search.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => search = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final f in ['All', 'Available', 'Used', 'Expired'])
                        ChoiceChip(
                          label: Text(
                            '$f · ${state.asData == null
                                ? '—'
                                : f == 'All'
                                ? keys.length
                                : counts[f]}',
                          ),
                          selected: filter == f,
                          onSelected: (_) => setState(() => filter = f),
                        ),
                    ],
                  ),
                  if (users.hasError ||
                      users.asData?.value.isEmpty == true) ...[
                    const SizedBox(height: 12),
                    Text(
                      users.hasError
                          ? 'Unable to load users. Refresh to enable key creation.'
                          : 'Create a user before generating a key.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (state.isLoading || busy) const LinearProgressIndicator(),
          if (state.hasError || (!state.isLoading && visible.isEmpty))
            _Panel(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  children: [
                    Icon(
                      state.hasError ? Icons.error_outline : Icons.key,
                      size: 36,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      state.hasError
                          ? 'Unable to load keys. Refresh to retry.'
                          : keys.isEmpty
                          ? 'No pre-auth keys yet.'
                          : 'No matching keys.',
                      textAlign: TextAlign.center,
                    ),
                    if (!state.hasError && keys.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            search = '';
                            filter = 'All';
                          });
                        },
                        child: const Text('Clear filters'),
                      ),
                  ],
                ),
              ),
            )
          else if (visible.isNotEmpty)
            _Panel(
              child: LayoutBuilder(
                builder: (context, c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (c.maxWidth >= 850)
                      Table(
                        defaultVerticalAlignment:
                            TableCellVerticalAlignment.middle,
                        columnWidths: const {
                          0: FlexColumnWidth(1.7),
                          1: FlexColumnWidth(1.2),
                          2: FlexColumnWidth(1),
                          3: FlexColumnWidth(1.4),
                          4: FlexColumnWidth(1.6),
                          5: FixedColumnWidth(56),
                        },
                        border: TableBorder(
                          horizontalInside: BorderSide(
                            color: theme.colorScheme.outline.withValues(
                              alpha: .5,
                            ),
                          ),
                        ),
                        children: [
                          TableRow(
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: .035,
                              ),
                            ),
                            children: [
                              for (final h in [
                                'Key',
                                'User',
                                'Status',
                                'Expiration',
                                'Options',
                                '',
                              ])
                                _cell(
                                  Text(
                                    h,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          for (final k in visible)
                            TableRow(
                              children: [for (final w in cells(k)) _cell(w)],
                            ),
                        ],
                      )
                    else
                      for (final k in visible) ...[
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: identity(k)),
                                  menu(k),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  status(k),
                                  Text(k.user?.name ?? 'No user'),
                                  Text(
                                    'Expires: ${date(k.expiration)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              options(k),
                            ],
                          ),
                        ),
                        const Divider(height: 1),
                      ],
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Showing ${visible.length} of ${keys.length} keys',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget identity(HeadscalePreAuthKey k) => Row(
    children: [
      Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .06),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.key, size: 18),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          k.prefix,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
  String date(DateTime d) => DateFormat('yyyy-MM-dd HH:mm').format(d.toLocal());
  Widget _cell(Widget child) =>
      Padding(padding: const EdgeInsets.all(12), child: child);
  List<Widget> cells(HeadscalePreAuthKey k) => [
    identity(k),
    Text(k.user?.name ?? 'No user'),
    Align(alignment: Alignment.centerLeft, child: status(k)),
    Text(date(k.expiration)),
    options(k),
    menu(k),
  ];
  Widget options(HeadscalePreAuthKey k) => Wrap(
    spacing: 5,
    runSpacing: 5,
    children: [
      for (final label in [
        k.reusable ? 'Reusable' : 'Single-use',
        if (k.ephemeral) 'Ephemeral',
        ...k.aclTags,
      ])
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: .06),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
    ],
  );
  Widget status(HeadscalePreAuthKey k) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = switch (k.status) {
      'Available' => dark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
      'Expired' => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
      'Used' => dark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9),
      _ => theme.colorScheme.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        k.status,
        style: theme.textTheme.bodySmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget menu(HeadscalePreAuthKey k) => PopupMenuButton<String>(
    enabled: !busy,
    onSelected: (v) => manage(k, v == 'delete'),
    itemBuilder: (_) => [
      if (k.status != 'Expired')
        const PopupMenuItem(value: 'expire', child: Text('Expire key')),
      const PopupMenuItem(value: 'delete', child: Text('Delete key')),
    ],
  );
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _CreateDialog extends StatefulWidget {
  final List<HeadscaleUser> users;
  final Future<HeadscalePreAuthKey> Function(
    String,
    bool,
    bool,
    int,
    List<String>,
  )
  submit;
  const _CreateDialog({required this.users, required this.submit});
  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  String? user;
  bool reusable = false, ephemeral = false, busy = false;
  String? error;
  final hours = TextEditingController(text: '24');
  final tags = TextEditingController();
  @override
  void dispose() {
    hours.dispose();
    tags.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final h = int.tryParse(hours.text.trim());
    final list = tags.text
        .split(RegExp(r'[,\s]+'))
        .where((t) => t.isNotEmpty)
        .toSet()
        .toList();
    if (user == null ||
        h == null ||
        h < 1 ||
        h > 87600 ||
        list.any(
          (t) => !RegExp(r'^tag:[a-zA-Z0-9][a-zA-Z0-9-]*$').hasMatch(t),
        )) {
      setState(
        () => error = 'Select a user, enter 1–87600 hours and valid ACL tags.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final key = await widget.submit(user!, reusable, ephemeral, h, list);
      if (mounted) {
        Navigator.pop(context, key);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Unable to create key. Check server state before retrying.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('Create pre-auth key'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Generate a key to register devices with your network.',
              ),
              const SizedBox(height: 20),
              Text(
                'Registration settings',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: user,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'User'),
                items: [
                  for (final u in widget.users)
                    DropdownMenuItem(
                      value: u.id,
                      child: Text(u.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: busy ? null : (v) => setState(() => user = v),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: hours,
                enabled: !busy,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Expires in (hours)',
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Key options',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Reusable'),
                subtitle: const Text('Allow multiple registrations'),
                value: reusable,
                onChanged: busy
                    ? null
                    : (v) => setState(() => reusable = v ?? false),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ephemeral'),
                subtitle: const Text('Register ephemeral nodes'),
                value: ephemeral,
                onChanged: busy
                    ? null
                    : (v) => setState(() => ephemeral = v ?? false),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tags,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'ACL tags (optional)',
                  hintText: 'tag:server, tag:office',
                ),
              ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(busy ? 'Creating…' : 'Create key'),
        ),
      ],
    ),
  );
}

class _KeyStat extends StatelessWidget {
  final String label, description;
  final int? value;
  final IconData icon;
  final Color color;
  const _KeyStat({
    required this.label,
    required this.description,
    required this.value,
    required this.icon,
    required this.color,
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Panel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 12),
            Text(label, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 6),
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
