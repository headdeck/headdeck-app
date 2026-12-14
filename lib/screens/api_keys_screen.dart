import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../models/headscale_api_key.dart';
import '../providers/auth_provider.dart';
import '../providers/network_provider.dart';

class ApiKeysScreen extends ConsumerStatefulWidget {
  const ApiKeysScreen({super.key});
  @override
  ConsumerState<ApiKeysScreen> createState() => _ApiKeysScreenState();
}

class _ApiKeysScreenState extends ConsumerState<ApiKeysScreen> {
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
    final key = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CreateDialog(
        submit: (hours) =>
            api.createApiKey(DateTime.now().add(Duration(hours: hours))),
      ),
    );
    if (!mounted) {
      return;
    }
    ref.invalidate(apiKeysProvider);
    if (key == null) {
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('API key created'),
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
                  'Copy this key and store it securely. Anyone with this key may have administrative access to your Headscale server.',
                ),
                const SizedBox(height: 12),
                _Panel(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(
                      key,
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
              await Clipboard.setData(ClipboardData(text: key));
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

  Future<void> manage(HeadscaleApiKey key, bool delete) async {
    final api = ref.read(headscaleApiProvider);
    if (!_canManage(key)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(delete ? 'Delete key?' : 'Expire key?'),
        content: Text(
          '${key.prefix}\n\n${delete ? 'This permanently removes the key.' : 'This prevents future API requests using the key.'}',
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
    if (!mounted || confirmed != true || !_canManage(key)) {
      return;
    }
    setState(() => busy = true);
    try {
      if (delete) {
        await api.deleteApiKey(key.prefix);
      } else {
        await api.expireApiKey(key.prefix);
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
        ref.invalidate(apiKeysProvider);
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(apiKeysProvider);
    final api = ref.watch(headscaleApiProvider);
    final keys = state.asData?.value ?? <HeadscaleApiKey>[];
    final visible =
        keys
            .where(
              (k) =>
                  (filter == 'All' || k.status == filter) &&
                  [k.prefix, k.id].any(
                    (v) =>
                        v.toLowerCase().contains(search.trim().toLowerCase()),
                  ),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final action = FilledButton.icon(
      onPressed: busy || state.isLoading ? null : create,
      icon: const Icon(Icons.add, size: 18),
      label: const Text('Create key'),
    );
    final counts = {
      for (final f in ['Available', 'Expired'])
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
                  'API keys',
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
                        ref.invalidate(apiKeysProvider);
                      },
                icon: const Icon(LucideIcons.refreshCw),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Manage administrative API keys for your Headscale network.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth >= 640 ? 3 : 1;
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
                      'Ready for API access',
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
          if (state.asData != null && !state.isLoading && !state.hasError) ...[
            _Panel(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(
                      keys.any((k) => api.isCurrentApiKey(k.prefix))
                          ? Icons.verified_user_outlined
                          : Icons.warning_amber_rounded,
                      color: keys.any((k) => api.isCurrentApiKey(k.prefix))
                          ? theme.colorScheme.primary
                          : theme.colorScheme.error,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        keys.any((k) => api.isCurrentApiKey(k.prefix))
                            ? 'Current session protected. Your current API key cannot be expired or deleted from this session.'
                            : 'Current session key could not be identified. Expire and delete actions are disabled.',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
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
                            'Administrative keys',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.asData == null
                                ? 'Manage administrative access'
                                : '${keys.length} API keys',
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
                      hintText: 'Search by key prefix or ID...',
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
                      for (final f in ['All', 'Available', 'Expired'])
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
                          ? 'No API keys yet.'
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
                                'Status',
                                'Created',
                                'Expiration',
                                'Last used',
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
                                children: [status(k)],
                              ),
                              const SizedBox(height: 10),
                              Text('Created: ${date(k.createdAt)}'),
                              Text('Expires: ${date(k.expiration)}'),
                              Text(
                                'Last used: ${k.lastSeen == null ? 'Never' : date(k.lastSeen!)}',
                              ),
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

  Widget identity(HeadscaleApiKey k) => Row(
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              k.prefix,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
              ),
            ),
            if (ref.read(headscaleApiProvider).isCurrentApiKey(k.prefix))
              Text(
                'Current session',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.primary),
              ),
          ],
        ),
      ),
    ],
  );
  String date(DateTime d) => DateFormat('yyyy-MM-dd HH:mm').format(d.toLocal());
  Widget _cell(Widget child) =>
      Padding(padding: const EdgeInsets.all(12), child: child);
  List<Widget> cells(HeadscaleApiKey k) => [
    identity(k),
    Align(alignment: Alignment.centerLeft, child: status(k)),
    Text(date(k.createdAt)),
    Text(date(k.expiration)),
    Text(k.lastSeen == null ? 'Never' : date(k.lastSeen!)),
    menu(k),
  ];
  bool _canManage(HeadscaleApiKey k) {
    final api = ref.read(headscaleApiProvider);
    final state = ref.read(apiKeysProvider);
    return !busy &&
        !state.isLoading &&
        !state.hasError &&
        !api.isCurrentApiKey(k.prefix) &&
        (state.asData?.value.any((key) => api.isCurrentApiKey(key.prefix)) ??
            false);
  }

  Widget status(HeadscaleApiKey k) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final color = switch (k.status) {
      'Available' => dark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
      'Expired' => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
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

  Widget menu(HeadscaleApiKey k) =>
      ref.read(headscaleApiProvider).isCurrentApiKey(k.prefix)
      ? const Tooltip(
          message: 'Current session protected',
          child: Icon(Icons.lock_outline, size: 20),
        )
      : PopupMenuButton<String>(
          enabled: _canManage(k),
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
  final Future<String> Function(int) submit;
  const _CreateDialog({required this.submit});
  @override
  State<_CreateDialog> createState() => _CreateDialogState();
}

class _CreateDialogState extends State<_CreateDialog> {
  bool busy = false;
  String? error;
  final hours = TextEditingController(text: '720');
  @override
  void dispose() {
    hours.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy) return;
    final h = int.tryParse(hours.text.trim());
    if (h == null || h < 1 || h > 87600) {
      setState(() => error = 'Enter 1–87600 hours.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final key = await widget.submit(h);
      if (mounted) Navigator.pop(context, key);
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
      title: const Text('Create API key'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Generate a key with administrative access to your Headscale server.',
              ),
              const SizedBox(height: 20),
              Text(
                'Expiration settings',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hours,
                enabled: !busy,
                keyboardType: TextInputType.number,
                onSubmitted: (_) => save(),
                decoration: const InputDecoration(
                  labelText: 'Expires in (hours)',
                  helperText: '720 hours = 30 days',
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'API keys grant administrative access. Store them securely and share only with trusted administrators.',
                    ),
                  ),
                ],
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
