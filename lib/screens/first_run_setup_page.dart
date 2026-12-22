import 'package:material_ui/material_ui.dart';

import '../utils/layout.dart';
import '../widgets/store_logo.dart';
import '../auth/local_auth_service.dart';

class FirstRunSetupPage extends StatefulWidget {
  const FirstRunSetupPage({
    required this.authService,
    required this.onAccountCreated,
    super.key,
  });

  final LocalAuthService authService;
  final ValueChanged<LocalUser> onAccountCreated;

  @override
  State<FirstRunSetupPage> createState() => _FirstRunSetupPageState();
}

class _FirstRunSetupPageState extends State<FirstRunSetupPage> {
  final _usernameController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmationController = TextEditingController();
  bool _isSaving = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final user = await widget.authService.createFirstAdmin(
        name: _nameController.text,
        username: _usernameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (mounted) widget.onAccountCreated(user);
    } on LocalAuthException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
            final wide = windowClass == WindowSizeClass.expanded;
            final padding = switch (windowClass) {
              WindowSizeClass.compact => 20.0,
              WindowSizeClass.medium => 24.0,
              WindowSizeClass.expanded => compact ? 24.0 : 32.0,
            };
            final verticalPadding = compact ? 12.0 : 24.0;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: padding,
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
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: wide
                        ? Row(
                            children: [
                              Expanded(child: _intro(context)),
                              SizedBox(width: compact ? 24 : 40),
                              SizedBox(
                                width: compact ? 420 : 440,
                                child: _formCard(context),
                              ),
                            ],
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _brand(context),
                              SizedBox(height: compact ? 16 : 24),
                              _formCard(context),
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _intro(BuildContext context) {
    final compact = useCompactLayout(context);
    return Padding(
      padding: const EdgeInsets.only(right: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _brand(context),
          SizedBox(height: compact ? 20 : 44),
          Text(
            'Your POS, ready on this device.',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: compact ? 30 : 36, height: 1.12),
          ),
          SizedBox(height: compact ? 8 : 16),
          Text(
            'Create the first owner account. Products, sales, and settings will '
            'be stored locally in a versioned JSON database.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontSize: compact ? 14 : null,
              height: compact ? 1.35 : null,
            ),
          ),
          SizedBox(height: compact ? 12 : 22),
          const _FeatureHint(
            icon: Icons.cloud_off_outlined,
            label: 'Works without a network connection',
          ),
          SizedBox(height: compact ? 8 : 12),
          const _FeatureHint(
            icon: Icons.data_object_rounded,
            label: 'Data is stored on this device',
          ),
        ],
      ),
    );
  }

  Widget _brand(BuildContext context) {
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

  Widget _formCard(BuildContext context) {
    final compact = useCompactLayout(context);
    return Card(
      elevation: 0,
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
                'Set up your POS',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: compact ? 4 : 8),
              Text(
                'This account will have owner permissions on this device.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              SizedBox(height: compact ? 12 : 22),
              TextFormField(
                key: const Key('owner-name'),
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Owner name',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter the owner name'
                    : null,
              ),
              SizedBox(height: compact ? 9 : 14),
              TextFormField(
                key: const Key('owner-username'),
                controller: _usernameController,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Username',
                  hintText: 'Defaults to your name',
                  prefixIcon: Icon(Icons.alternate_email),
                ),
              ),
              SizedBox(height: compact ? 8 : 12),
              TextFormField(
                key: const Key('owner-email'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (!email.contains('@') || !email.contains('.')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              SizedBox(height: compact ? 9 : 14),
              TextFormField(
                key: const Key('owner-password'),
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Password (at least 8 characters)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) => value == null || value.length < 8
                    ? 'Use at least 8 characters'
                    : null,
              ),
              SizedBox(height: compact ? 9 : 14),
              TextFormField(
                key: const Key('owner-password-confirmation'),
                controller: _confirmationController,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _createAccount(),
                decoration: const InputDecoration(
                  labelText: 'Confirm password',
                  prefixIcon: Icon(Icons.lock_reset_rounded),
                ),
                validator: (value) => value != _passwordController.text
                    ? 'Passwords do not match'
                    : null,
              ),
              if (_errorMessage != null) ...[
                SizedBox(height: compact ? 8 : 14),
                Text(
                  _errorMessage!,
                  key: const Key('setup-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              SizedBox(height: compact ? 12 : 22),
              FilledButton(
                key: const Key('create-owner'),
                onPressed: _isSaving ? null : _createAccount,
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create owner account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureHint extends StatelessWidget {
  const _FeatureHint({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 10),
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }
}
