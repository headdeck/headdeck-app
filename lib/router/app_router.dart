import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/auth_provider.dart';
import '../screens/dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/users_screen.dart';
import '../screens/nodes_screen.dart';
import '../screens/routes_screen.dart';
import '../screens/preauth_keys_screen.dart';
import '../screens/api_keys_screen.dart';
import '../screens/startup_screen.dart';
import '../widgets/app_shell.dart';
import '../screens/policy_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);

  ref.listen(authProvider, (previous, next) {
    refresh.value++;
  });

  final router = GoRouter(
    initialLocation: '/startup',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final session = auth.asData?.value;
      final location = state.matchedLocation;

      if (session == null || session.status == AuthStatus.locked) {
        return location == '/startup' ? null : '/startup';
      }

      if (session.status == AuthStatus.unauthenticated) {
        return location == '/login' ? null : '/login';
      }

      if (location == '/startup' || location == '/login') {
        return '/';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/startup',
        builder: (context, state) => const StartupScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      ShellRoute(
        builder: (context, state, child) {
          return AppShell(location: state.uri.path, child: child);
        },
        routes: [
          GoRoute(
            path: '/',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: DashboardScreen()),
          ),
          GoRoute(
            path: '/settings',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SettingsScreen()),
          ),
          GoRoute(
            path: '/users',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: UsersScreen()),
          ),
          GoRoute(
            path: '/nodes',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: NodesScreen()),
          ),
          GoRoute(
            path: '/routes',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: RoutesScreen()),
          ),
          GoRoute(
            path: '/pre-auth-keys',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: PreAuthKeysScreen()),
          ),
          GoRoute(
            path: '/api-keys',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ApiKeysScreen()),
          ),
          GoRoute(
            path: '/policy',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: PolicyScreen()),
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });

  return router;
});
