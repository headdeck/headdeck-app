import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/theme_provider.dart';
import 'app_sidebar.dart';

class AppShell extends ConsumerStatefulWidget {
  final String location;
  final Widget child;

  const AppShell({super.key, required this.location, required this.child});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  static const _desktopBreakpoint = 900.0;
  static const _sidebarWidth = 240.0;

  bool _sidebarVisible = true;

  String get _pageTitle {
    final destinations = [dashboardDestination, ...managementDestinations, settingsDestination];

    for (final destination in destinations) {
      if (widget.location == destination.path ||
          (destination.path != '/' && widget.location.startsWith('${destination.path}/'))) {
        return destination.label;
      }
    }

    return 'HeadDeck';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= _desktopBreakpoint;

        return Scaffold(
          drawer: desktop
              ? null
              : Drawer(
                  width: 280,
                  shape: const RoundedRectangleBorder(),
                  child: Builder(
                    builder: (drawerContext) => AppSidebar(
                      location: widget.location,
                      onNavigate: () {
                        Navigator.of(drawerContext).pop();
                      },
                    ),
                  ),
                ),
          body: SafeArea(
            child: Row(
              children: [
                if (desktop && _sidebarVisible) ...[
                  SizedBox(
                    width: _sidebarWidth,
                    child: AppSidebar(location: widget.location),
                  ),
                  const VerticalDivider(width: 1),
                ],
                Expanded(
                  child: Column(
                    children: [
                      Builder(
                        builder: (scaffoldContext) {
                          return Container(
                            height: 56,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              children: [
                                IconButton(
                                  tooltip: 'Toggle navigation',
                                  icon: Icon(desktop ? LucideIcons.panelLeft : LucideIcons.menu, size: 20),
                                  onPressed: () {
                                    if (desktop) {
                                      setState(() {
                                        _sidebarVisible = !_sidebarVisible;
                                      });
                                    } else {
                                      Scaffold.of(scaffoldContext).openDrawer();
                                    }
                                  },
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(_pageTitle, style: theme.textTheme.titleSmall)),
                                _themeToggle(),
                              ],
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1),
                      Expanded(child: widget.child),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _themeToggle() {
    final mode = ref.watch(themeProvider).asData?.value ?? ThemeMode.system;

    final (icon, nextMode) = switch (mode) {
      ThemeMode.light => (LucideIcons.sun, ThemeMode.dark),
      ThemeMode.dark => (LucideIcons.moon, ThemeMode.system),
      ThemeMode.system => (LucideIcons.monitor, ThemeMode.light),
    };

    return IconButton(
      tooltip: 'Switch to ${nextMode.name} theme',
      icon: Icon(icon, size: 20),
      onPressed: () {
        ref.read(themeProvider.notifier).setTheme(nextMode);
      },
    );
  }
}
