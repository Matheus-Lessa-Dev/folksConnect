import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/network/api_client.dart';
import 'core/funnel_stages.dart';
import 'core/theme/folks_theme.dart';
import 'features/auth/authentication_service.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/home/home_screen.dart';
import 'features/kanban/kanban_controller.dart';
import 'features/kanban/kanban_screen.dart';
import 'features/settings/settings_controller.dart';
import 'features/settings/settings_screen.dart';
import 'features/vacancy_funnel/vacancy_funnel_controller.dart';
import 'features/vacancy_funnel/vacancy_funnel_screen.dart';
import 'features/splash/splash_screen.dart';
import 'shared/widgets/folks_logo.dart';

class FolksConnectApp extends StatefulWidget {
  const FolksConnectApp({
    super.key,
    this.authentication = const DemoAuthenticationService(),
    this.apiClient,
  });

  final AuthenticationService authentication;
  final ApiClient? apiClient;

  @override
  State<FolksConnectApp> createState() => _FolksConnectAppState();
}

class _FolksConnectAppState extends State<FolksConnectApp> {
  static const _homeRoute = '/inicio';
  static const _workspaceRoutes = {
    _homeRoute,
    '/kanban',
    '/dashboard',
    '/funil-vagas',
    '/configuracoes',
  };
  bool _authenticated = false;
  String? _loggedInUserName;

  late final _router = GoRouter(
    redirect: (context, state) {
      final path = state.uri.path;
      if (_workspaceRoutes.contains(path) && !_authenticated) {
        return Uri(
          path: '/login',
          queryParameters: {'redirect': path},
        ).toString();
      }
      if (_authenticated && (path == '/' || path == '/login')) {
        return _homeRoute;
      }
      if (path != '/' && path != '/login' && !_workspaceRoutes.contains(path)) {
        return _authenticated ? _homeRoute : '/login';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) =>
            _StartupFlow(onReady: () => context.go('/login')),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => LoginScreen(
          authentication: widget.authentication,
          onAuthenticated: (name) {
            _authenticated = true;
            _loggedInUserName = name;
            final destination = state.uri.queryParameters['redirect'];
            context.go(
              _workspaceRoutes.contains(destination)
                  ? destination!
                  : _homeRoute,
            );
          },
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => _AuthenticatedWorkspace(
          apiClient: widget.apiClient,
          userName: _loggedInUserName,
          child: child,
        ),
        routes: [
          GoRoute(
            path: _homeRoute,
            builder: (context, state) => HomeScreen(
              controller: _WorkspaceScope.of(context)._kanban,
              userName: _WorkspaceScope.of(context).userName,
            ),
          ),
          GoRoute(
            path: '/kanban',
            builder: (context, state) => KanbanScreen(
              controller: _WorkspaceScope.of(context)._kanban,
              onSignOut: _signOut,
            ),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => DashboardScreen(
              controller: _WorkspaceScope.of(context)._kanban,
            ),
          ),
          GoRoute(
            path: '/funil-vagas',
            builder: (context, state) => VacancyFunnelScreen(
              controller: _WorkspaceScope.of(context)._funnel,
              onSignOut: _signOut,
            ),
          ),
          GoRoute(
            path: '/configuracoes',
            builder: (context, state) => SettingsScreen(
              controller: _WorkspaceScope.of(context)._settings,
            ),
          ),
        ],
      ),
    ],
  );

  void _signOut() {
    _authenticated = false;
    _router.go('/login');
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Folks Connect',
      debugShowCheckedModeBanner: false,
      theme: FolksTheme.dark,
      routerConfig: _router,
    );
  }
}

class _StartupFlow extends StatefulWidget {
  const _StartupFlow({required this.onReady});

  final VoidCallback onReady;

  @override
  State<_StartupFlow> createState() => _StartupFlowState();
}

class _StartupFlowState extends State<_StartupFlow> {
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final delay = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 900);
    precacheImage(const AssetImage(FolksLogo.asset), context).then((_) {
      if (!mounted) return;
      _timer = Timer(delay, () {
        if (mounted) widget.onReady();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SplashScreen();
}

class _AuthenticatedWorkspace extends StatefulWidget {
  const _AuthenticatedWorkspace({
    required this.child,
    this.apiClient,
    this.userName,
  });
  final Widget child;
  final ApiClient? apiClient;
  final String? userName;

  @override
  State<_AuthenticatedWorkspace> createState() =>
      _AuthenticatedWorkspaceState();
}

class _AuthenticatedWorkspaceState extends State<_AuthenticatedWorkspace> {
  late final FunnelStages _stages;
  late final KanbanController _kanban;
  late final VacancyFunnelController _funnel;
  late final SettingsController _settings;

  String? get userName => widget.userName;

  @override
  void initState() {
    super.initState();

    _stages = FunnelStages();

    _settings = SettingsController(
      stages: _stages,
      apiClient: widget.apiClient,
    );

    final name = widget.userName?.trim().toLowerCase();
    if (name != null) {
      if (name.contains('ana')) {
        _settings.activeEmail = 'ana@example.com';
      } else if (name.contains('matheus')) {
        _settings.activeEmail = 'matheus@example.com';
      } else if (name.contains('eduarda')) {
        _settings.activeEmail = 'eduarda@example.com';
      } else if (name.contains('joão') || name.contains('joao')) {
        _settings.activeEmail = 'joao@example.com';
      } else if (name.contains('joabe')) {
        _settings.activeEmail = 'joabe@gmail.com';
      }
    }

    _kanban = KanbanController(
      stages: _stages,
      settings: _settings,
      apiClient: widget.apiClient,
    )..fetchTasks();

    _funnel = VacancyFunnelController(
      stages: _stages,
      settings: _settings,
      apiClient: widget.apiClient,
    )..fetchVacancies();
  }

  @override
  void dispose() {
    _kanban.dispose();
    _funnel.dispose();
    _settings.dispose();
    _stages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: FolksTheme.kanban,
    child: _WorkspaceScope(workspace: this, child: widget.child),
  );
}

class _WorkspaceScope extends InheritedWidget {
  const _WorkspaceScope({required this.workspace, required super.child});

  final _AuthenticatedWorkspaceState workspace;

  static _AuthenticatedWorkspaceState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WorkspaceScope>()!.workspace;

  String? get userName => workspace.widget.userName;

  @override
  bool updateShouldNotify(_WorkspaceScope oldWidget) =>
      workspace != oldWidget.workspace;
}
