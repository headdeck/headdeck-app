import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final auth = ref.watch(authProvider).asData?.value;
    final config = auth?.config;
    final mode = ref.watch(themeProvider).asData?.value ?? ThemeMode.system;
    final busy = auth?.busy ?? false;
    final supported = auth?.deviceAuthSupported ?? false;
    final enabled = auth?.deviceAuthEnabled ?? false;
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 24),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Settings',
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Manage your HeadDeck preferences.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              _Section(
                title: 'Appearance',
                description: 'Customize the appearance of HeadDeck.',
                icon: LucideIcons.sunMoon,
                color: const Color(0xFF8B5CF6),
                children: [
                  Text('Application theme', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cards = [
                        for (final option in [
                          ThemeMode.light,
                          ThemeMode.dark,
                          ThemeMode.system,
                        ])
                          _ThemeCard(
                            mode: option,
                            selected: mode == option,
                            onTap: () => ref
                                .read(themeProvider.notifier)
                                .setTheme(option),
                          ),
                      ];
                      if (constraints.maxWidth < 360) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final card in cards)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: card,
                              ),
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(child: cards[i]),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    switch (mode) {
                      ThemeMode.system =>
                        'Automatically follow your device’s appearance.',
                      ThemeMode.light => 'Always use the light appearance.',
                      ThemeMode.dark => 'Always use the dark appearance.',
                    },
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Section(
                title: 'Security',
                description: 'Manage access to your application.',
                icon: LucideIcons.shieldCheck,
                color: const Color(0xFF22C55E),
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(LucideIcons.fingerprint),
                    title: const Text('Device authentication'),
                    subtitle: Text(
                      supported
                          ? 'Require device authentication to unlock HeadDeck.'
                          : 'Unavailable on this device.',
                    ),
                    value: enabled,
                    onChanged: busy || !supported
                        ? null
                        : (value) async {
                            final success = await ref
                                .read(authProvider.notifier)
                                .setDeviceAuthEnabled(value);
                            if (!context.mounted) return;
                            if (!success) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Security preference was not changed.',
                                  ),
                                ),
                              );
                            }
                          },
                  ),
                  const SizedBox(height: 12),
                  if (busy)
                    const LinearProgressIndicator()
                  else
                    _Notice(
                      icon: supported && enabled
                          ? LucideIcons.shieldCheck
                          : LucideIcons.fingerprint,
                      color: supported && enabled
                          ? const Color(0xFF22C55E)
                          : theme.colorScheme.onSurfaceVariant,
                      title: !supported
                          ? 'Device authentication unavailable'
                          : enabled
                          ? 'Device authentication enabled'
                          : 'Device authentication disabled',
                      description: !supported
                          ? 'This setting is not supported on the current device.'
                          : enabled
                          ? 'HeadDeck requires device authentication when unlocking.'
                          : 'Device authentication is not required to unlock HeadDeck.',
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _Section(
                title: 'Server',
                description: 'Current Headscale connection.',
                icon: LucideIcons.server,
                color: const Color(0xFF3B82F6),
                children: [
                  _Information(label: 'Server URL', value: config?.serverUrl),
                  const SizedBox(height: 16),
                  _Information(label: 'API prefix', value: config?.apiPrefix),
                  if (config != null) ...[
                    const SizedBox(height: 16),
                    _Notice(
                      icon: config.isSecure
                          ? LucideIcons.shieldCheck
                          : LucideIcons.triangleAlert,
                      color: config.isSecure
                          ? const Color(0xFF22C55E)
                          : const Color(0xFFF59E0B),
                      title: config.isSecure
                          ? 'HTTPS connection'
                          : 'Unencrypted HTTP connection',
                      description: config.isSecure
                          ? 'Configured to use encrypted transport.'
                          : 'API requests may expose credentials over an unencrypted connection.',
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title, description;
  final IconData icon;
  final Color color;
  final List<Widget> children;
  const _Section({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.children,
  });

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
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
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
              ],
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final ThemeMode mode;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeCard({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final label = switch (mode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System',
    };
    return Semantics(
      button: true,
      selected: selected,
      label: '$label theme',
      child: Material(
        color: selected
            ? colors.primary.withValues(alpha: .06)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected ? colors.primary : colors.outline,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: [
                AspectRatio(
                  aspectRatio: 1.65,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: CustomPaint(painter: _ThemePreview(mode)),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        style: theme.textTheme.labelLarge,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.check_circle, color: colors.primary, size: 16),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemePreview extends CustomPainter {
  final ThemeMode mode;
  const _ThemePreview(this.mode);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 120, size.height / 82);
    void draw(bool dark) {
      final background = dark
          ? const Color(0xFF181B21)
          : const Color(0xFFF1F5F9);
      final panel = dark ? const Color(0xFF303641) : const Color(0xFFFFFFFF);
      final muted = dark ? const Color(0xFF596273) : const Color(0xFFCBD5E1);
      void rect(double x, double y, double w, double h, Color color) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            const Radius.circular(3),
          ),
          Paint()..color = color,
        );
      }

      rect(0, 0, 120, 82, background);
      rect(4, 4, 112, 10, panel);
      rect(4, 18, 27, 60, panel);
      for (final y in [24.0, 34.0, 44.0, 54.0]) {
        rect(8, y, 18, 4, muted);
      }
      rect(36, 20, 35, 23, panel);
      rect(77, 20, 37, 23, panel);
      rect(36, 49, 78, 27, panel);
      rect(41, 26, 15, 4, const Color(0xFF60A5FA));
      rect(82, 26, 15, 4, const Color(0xFF22C55E));
      rect(41, 55, 64, 4, muted);
      rect(41, 64, 48, 4, muted);
    }

    draw(mode == ThemeMode.dark);
    if (mode == ThemeMode.system) {
      canvas.save();
      canvas.clipRect(const Rect.fromLTWH(60, 0, 60, 82));
      draw(true);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ThemePreview oldDelegate) =>
      oldDelegate.mode != mode;
}

class _Information extends StatelessWidget {
  final String label;
  final String? value;
  const _Information({required this.label, required this.value});
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4, right: 4),
          decoration: BoxDecoration(
            border: Border.all(color: theme.colorScheme.outline),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  value ?? 'Unavailable',
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
              IconButton(
                tooltip: 'Copy $label',
                icon: const Icon(LucideIcons.copy, size: 18),
                onPressed: value == null
                    ? null
                    : () async {
                        try {
                          await Clipboard.setData(ClipboardData(text: value!));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('$label copied.')),
                            );
                          }
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Unable to copy.')),
                            );
                          }
                        }
                      },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title, description;
  const _Notice({
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
  });
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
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
        ],
      ),
    );
  }
}
