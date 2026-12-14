import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

import '../providers/auth_provider.dart';
import '../utils/policy_format.dart';

class PolicyScreen extends ConsumerStatefulWidget {
  const PolicyScreen({super.key});

  @override
  ConsumerState<PolicyScreen> createState() => _PolicyScreenState();
}

class _PolicyScreenState extends ConsumerState<PolicyScreen> {
  final _controller = CodeLineEditingController.fromText('');
  String? _original;
  String? _error;
  bool _busy = true;
  bool get _dirty => _original != null && _controller.text != _original;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (mounted) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _message(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] is String) {
        return data['message'] as String;
      }
      return 'Policy request failed (${error.response?.statusCode ?? 'connection error'}). Check whether policy management is enabled on Headscale.';
    }
    if (error is FormatException) {
      return error.message;
    }
    return 'Policy operation failed.';
  }

  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final policy = await ref.read(headscaleApiProvider).getPolicy();
      if (!mounted) {
        return;
      }
      _controller.text = policy;
      _original = _controller.text;
    } catch (error) {
      if (mounted) {
        _error = _message(error);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _refresh() async {
    if (_busy) return;
    if (_dirty &&
        !await _confirm(
          'Discard changes?',
          'Reload the policy from Headscale and discard local edits?',
        )) {
      return;
    }
    if (mounted) {
      await _load();
    }
  }

  Future<void> _save() async {
    if (_busy || !_dirty || _controller.text.trim().isEmpty) return;
    if (!await _confirm(
          'Save policy?',
          'Changes may affect network access for all devices. Continue?',
        ) ||
        !mounted) {
      return;
    }
    final draft = _controller.text;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final api = ref.read(headscaleApiProvider);
      final latest = await api.getPolicy();
      if (!mounted) {
        return;
      }
      if (latest.replaceAll('\r\n', '\n') !=
          _original?.replaceAll('\r\n', '\n')) {
        throw const FormatException(
          'The server policy has changed. Copy your edits before refreshing.',
        );
      }
      final saved = await api.setPolicy(draft);
      if (!mounted) {
        return;
      }
      _controller.text = saved;
      _original = _controller.text;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Policy saved.')));
    } catch (error) {
      if (mounted) {
        _error = _message(error);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _format() {
    if (_busy || _original == null) return;
    try {
      final formatted = formatPolicy(_controller.text);
      setState(() {
        _controller.text = formatted;
        _error = null;
      });
    } catch (error) {
      setState(() => _error = _message(error));
    }
  }

  Future<void> _reset() async {
    if (_busy || !_dirty) return;
    if (await _confirm('Reset changes?', 'Restore the last loaded policy?') &&
        mounted &&
        !_busy) {
      setState(() {
        _controller.text = _original!;
        _error = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final ready = !_busy && _original != null;
    final dark = theme.brightness == Brightness.dark;
    final statusColor = _dirty
        ? (dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E))
        : (dark ? const Color(0xFF86EFAC) : const Color(0xFF166534));
    final draft = _controller.text;
    final status = _busy
        ? 'Working…'
        : _original == null
        ? 'Unavailable'
        : _dirty
        ? 'Unsaved changes'
        : 'No unsaved changes';
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return Padding(
          padding: EdgeInsets.all(compact ? 12 : 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Policy',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Refresh policy',
                    onPressed: _busy ? null : _refresh,
                    icon: const Icon(LucideIcons.refreshCw),
                  ),
                ],
              ),
              Text(
                'Manage your Headscale access control policy.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              SizedBox(height: compact ? 12 : 20),
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.error.withValues(alpha: .07),
                    border: Border.all(
                      color: colors.error.withValues(alpha: .35),
                    ),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: colors.error, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 80),
                          child: SingleChildScrollView(
                            child: SelectableText(
                              _error!,
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Expanded(
                child: Material(
                  color: colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: colors.outline),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.all(compact ? 10 : 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF3B82F6)
                                        .withValues(alpha: .12),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                    Icons.code,
                                    color: Color(0xFF3B82F6),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Access control policy',
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                      Text('JSON / HuJSON', style: muted),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: ready ? _format : null,
                                  icon: const Icon(
                                    Icons.format_align_left,
                                    size: 18,
                                  ),
                                  label: const Text('Format'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: ready && _dirty ? _reset : null,
                                  icon: const Icon(Icons.undo, size: 18),
                                  label: const Text('Reset'),
                                ),
                                FilledButton.icon(
                                  onPressed:
                                      ready && _dirty && draft.trim().isNotEmpty
                                      ? _save
                                      : null,
                                  icon: const Icon(
                                    Icons.save_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Save changes'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_busy)
                        const LinearProgressIndicator()
                      else
                        const Divider(height: 1),
                      Expanded(
                        child: _original == null
                            ? Center(
                                child: SingleChildScrollView(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (_busy)
                                          const CircularProgressIndicator()
                                        else
                                          Icon(
                                            Icons.code,
                                            size: 36,
                                            color: colors.onSurfaceVariant,
                                          ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _busy
                                              ? 'Loading policy…'
                                              : 'Policy unavailable.',
                                        ),
                                        if (!_busy) ...[
                                          const SizedBox(height: 12),
                                          OutlinedButton(
                                            onPressed: _refresh,
                                            child: const Text('Retry'),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            : CodeEditor(
                                controller: _controller,
                                readOnly: _busy,
                                wordWrap: false,
                                onChanged: (_) => setState(() {}),
                                style: CodeEditorStyle(
                                  codeTheme: CodeHighlightTheme(
                                    languages: {
                                      'json': CodeHighlightThemeMode(
                                        mode: langJson,
                                      ),
                                    },
                                    theme: dark
                                        ? atomOneDarkTheme
                                        : atomOneLightTheme,
                                  ),
                                ),
                                indicatorBuilder:
                                    (context, controller, chunks, notifier) =>
                                        DefaultCodeLineNumber(
                                          controller: controller,
                                          notifier: notifier,
                                        ),
                              ),
                      ),
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _busy
                                      ? Icons.schedule
                                      : _original == null
                                      ? Icons.info_outline
                                      : _dirty
                                      ? Icons.edit_outlined
                                      : Icons.check_circle_outline,
                                  size: 15,
                                  color: _busy || _original == null
                                      ? colors.onSurfaceVariant
                                      : statusColor,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  status,
                                  style: muted?.copyWith(
                                    color: _busy || _original == null
                                        ? colors.onSurfaceVariant
                                        : statusColor,
                                  ),
                                ),
                              ],
                            ),
                            if (_original != null)
                              Text(
                                '${draft.split('\n').length} lines · ${draft.runes.length} characters',
                                style: muted,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
