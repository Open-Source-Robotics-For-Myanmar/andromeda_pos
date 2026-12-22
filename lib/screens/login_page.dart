import 'package:material_ui/material_ui.dart';

import '../utils/layout.dart';
import '../widgets/store_logo.dart';
import '../auth/local_auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    required this.authService,
    required this.onAuthenticated,
    super.key,
  });

  final LocalAuthService authService;
  final ValueChanged<LocalUser> onAuthenticated;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final session = await widget.authService.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (mounted) widget.onAuthenticated(session);
    } on LocalAuthException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = useCompactLayout(context);
            final windowClass = windowSizeClassForWidth(constraints.maxWidth);
            final isWide = windowClass == WindowSizeClass.expanded;
            final horizontalPadding = switch (windowClass) {
              WindowSizeClass.compact => 20.0,
              WindowSizeClass.medium => 24.0,
              WindowSizeClass.expanded => compact ? 24.0 : 32.0,
            };
            final verticalPadding = compact ? 12.0 : 24.0;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPadding,
                vertical: verticalPadding,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - verticalPadding * 2)
                      .clamp(0, double.infinity)
                      .toDouble(),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1060),
                    child: isWide
                        ? _wideLayout(context)
                        : _narrowLayout(context),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _wideLayout(BuildContext context) {
    final compact = useCompactLayout(context);
    return Row(
      children: [
        Expanded(child: _welcomePanel(context)),
        SizedBox(width: compact ? 24 : 44),
        SizedBox(width: compact ? 380 : 420, child: _loginCard(context)),
      ],
    );
  }

  Widget _narrowLayout(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _brandMark(context),
        SizedBox(height: useCompactLayout(context) ? 16 : 28),
        _loginCard(context),
      ],
    );
  }

  Widget _welcomePanel(BuildContext context) {
    final compact = useCompactLayout(context);
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _brandMark(context),
          SizedBox(height: compact ? 22 : 48),
          Text(
            'A calmer way to run your shop.',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: compact ? 30 : 38, height: 1.12),
          ),
          SizedBox(height: compact ? 10 : 18),
          Text(
            'Sign in to manage sales, inventory, and daily operations from one place.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: compact ? 15 : 17,
              height: compact ? 1.35 : null,
            ),
          ),
          SizedBox(height: compact ? 18 : 30),
          Row(
            children: [
              Icon(Icons.touch_app_rounded, color: colors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Designed for touch-first devices',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _brandMark(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const StoreLogo(),
        const SizedBox(width: 13),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Andromeda', style: Theme.of(context).textTheme.titleLarge),
              Text(
                'POINT OF SALE',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.5,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _loginCard(BuildContext context) {
    final compact = useCompactLayout(context);
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(compact ? 20 : 24),
        side: const BorderSide(color: Color(0xFFE6ECE9)),
      ),
      child: Padding(
        padding: EdgeInsets.all(compact ? 20 : 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Welcome back',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: compact ? 4 : 8),
              Text(
                'Sign in with your POS account to continue.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              SizedBox(height: compact ? 14 : 26),
              TextFormField(
                key: const Key('email'),
                controller: _emailController,
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.username],
                decoration: const InputDecoration(
                  labelText: 'Email or username',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) {
                    return 'Enter your email or username';
                  }
                  return null;
                },
              ),
              SizedBox(height: compact ? 10 : 16),
              TextFormField(
                key: const Key('password'),
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onFieldSubmitted: (_) => _signIn(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Show password'
                        : 'Hide password',
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.length < 6) {
                    return 'Password must be at least 6 characters';
                  }
                  return null;
                },
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: compact ? 10 : 16),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _errorMessage!,
                    key: const Key('login-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
              SizedBox(height: compact ? 14 : 24),
              FilledButton(
                key: const Key('sign-in'),
                onPressed: _isSubmitting ? null : _signIn,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Sign in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
