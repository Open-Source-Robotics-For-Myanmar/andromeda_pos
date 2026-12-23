import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'auth/local_auth_service.dart';
import 'data/backup_service.dart';
import 'data/pos_repository.dart';
import 'screens/first_run_setup_page.dart';
import 'screens/home_page.dart';
import 'screens/login_page.dart';
import 'theme.dart';
import 'utils/layout.dart';
import 'widgets/floating_keyboard.dart';

final _posTheme = buildPosTheme();
final _compactPosTheme = buildPosTheme(compact: true);
final _darkPosTheme = buildPosTheme(brightness: Brightness.dark);
final _compactDarkPosTheme = buildPosTheme(
  compact: true,
  brightness: Brightness.dark,
);

class AndromedaPosApp extends StatefulWidget {
  const AndromedaPosApp({required this.repository, this.backups, super.key});

  final BackupService? backups;
  final PosRepository repository;

  @override
  State<AndromedaPosApp> createState() => _AndromedaPosAppState();
}

class _AndromedaPosAppState extends State<AndromedaPosApp> {
  late final LocalAuthService _authService = LocalAuthService(
    widget.repository,
  );
  late Future<bool> _hasUsers;
  LocalUser? _session;
  bool _darkTheme = false;

  @override
  void initState() {
    super.initState();
    _hasUsers = _authService.hasUsers();
    unawaited(_loadThemePreference());
    widget.backups?.start();
  }

  Future<void> _loadThemePreference() async {
    try {
      final preference = await widget.repository.findById(
        'settings',
        'ui_preferences',
      );
      if (mounted) {
        setState(() => _darkTheme = preference?['darkTheme'] == true);
      }
    } catch (_) {
      // Appearance preferences are optional; keep the light theme on failure.
    }
  }

  Future<void> _setDarkTheme(bool enabled) async {
    setState(() => _darkTheme = enabled);
    try {
      await widget.repository.save('settings', {
        '_id': 'ui_preferences',
        'darkTheme': enabled,
      });
    } catch (_) {
      if (mounted) setState(() => _darkTheme = !enabled);
    }
  }

  @override
  void dispose() {
    widget.backups?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Andromeda POS',
      debugShowCheckedModeBanner: false,
      theme: _posTheme,
      darkTheme: _darkPosTheme,
      themeMode: _darkTheme ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final compact = useCompactLayout(context);
        return DisplayFeatureSubScreen(
          anchorPoint: Offset.zero,
          child: Theme(
            data: _darkTheme
                ? (compact ? _compactDarkPosTheme : _darkPosTheme)
                : (compact ? _compactPosTheme : _posTheme),
            child: FloatingKeyboardHost(
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: FutureBuilder<bool>(
        future: _hasUsers,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _StartupErrorPage(error: snapshot.error.toString());
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const _StartupPage();
          }

          if (_session != null) {
            return HomePage(
              key: const ValueKey('home'),
              repository: widget.repository,
              backups: widget.backups,
              user: _session!,
              darkTheme: _darkTheme,
              onDarkThemeChanged: _setDarkTheme,
              onSignOut: () => setState(() => _session = null),
            );
          }
          if (snapshot.data != true) {
            return FirstRunSetupPage(
              key: const ValueKey('setup'),
              authService: _authService,
              onAccountCreated: (user) {
                setState(() {
                  _session = user;
                  _hasUsers = Future<bool>.value(true);
                });
              },
            );
          }
          return LoginPage(
            key: const ValueKey('login'),
            authService: _authService,
            onAuthenticated: (user) => setState(() => _session = user),
          );
        },
      ),
    );
  }
}

class _StartupPage extends StatelessWidget {
  const _StartupPage();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _StartupErrorPage extends StatelessWidget {
  const _StartupErrorPage({required this.error});

  final String error;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline_rounded,
                size: 44,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 16),
              Text(
                'Could not open the local POS database.',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              SelectableText(error, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    ),
  );
}
