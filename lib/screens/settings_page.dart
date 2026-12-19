import 'package:material_ui/material_ui.dart';

import '../auth/local_auth_service.dart';
import '../data/pos_service.dart';
import '../widgets/common_widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.service,
    required this.authService,
    required this.currentUser,
    required this.onDataChanged,
    super.key,
  });

  final PosService service;
  final LocalAuthService authService;
  final LocalUser currentUser;
  final VoidCallback onDataChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _settingsFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _logoController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _marqueeController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _loading = true;
  bool _savingSettings = false;
  bool _changingPassword = false;
  String? _settingsError;
  String? _passwordError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _logoController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _marqueeController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final setting = await widget.service.setting();
      if (!mounted) return;
      _nameController.text = setting.name;
      _logoController.text = setting.logo;
      _phoneController.text = setting.phone;
      _addressController.text = setting.address;
      _marqueeController.text = setting.marquee;
      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _settingsError = 'Could not load settings: $error';
      });
    }
  }

  Future<void> _saveSettings() async {
    if (!_settingsFormKey.currentState!.validate()) return;
    setState(() {
      _savingSettings = true;
      _settingsError = null;
    });
    try {
      await widget.service.saveSetting(
        name: _nameController.text,
        logo: _logoController.text,
        phone: _phoneController.text,
        address: _addressController.text,
        marquee: _marqueeController.text,
      );
      widget.onDataChanged();
      if (mounted) showPosSnack(context, 'Store settings saved.');
    } on PosException catch (error) {
      if (mounted) setState(() => _settingsError = error.message);
    } catch (error) {
      if (mounted) setState(() => _settingsError = 'Could not save: $error');
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _changePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;
    setState(() {
      _changingPassword = true;
      _passwordError = null;
    });
    try {
      await widget.authService.signIn(
        email: widget.currentUser.email,
        password: _currentPasswordController.text,
      );
      await widget.authService.changePassword(
        userId: widget.currentUser.id,
        newPassword: _newPasswordController.text,
      );
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      if (mounted) showPosSnack(context, 'Password updated.');
    } on LocalAuthException catch (error) {
      if (mounted) {
        setState(() {
          _passwordError = error.message == 'Invalid email or password.'
              ? 'Current password is incorrect.'
              : error.message;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _passwordError = 'Could not update password: $error');
      }
    } finally {
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 840;
              final storeCard = _buildStoreCard(context);
              final passwordCard = _buildPasswordCard(context);
              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: storeCard),
                    const SizedBox(width: 18),
                    Expanded(flex: 2, child: passwordCard),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  storeCard,
                  const SizedBox(height: 18),
                  passwordCard,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStoreCard(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _settingsFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Store profile', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Shown on receipts and around the cashier screen.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              if (_settingsError != null) ...[
                ErrorNotice(message: _settingsError!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('setting-name'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Store name *'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a store name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('setting-phone'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _marqueeController,
                decoration: const InputDecoration(
                  labelText: 'Cashier marquee message',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _logoController,
                decoration: const InputDecoration(labelText: 'Logo URL or path'),
              ),
              const SizedBox(height: 18),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  key: const Key('save-settings-button'),
                  onPressed: _savingSettings ? null : _saveSettings,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_savingSettings ? 'Saving…' : 'Save settings'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPasswordCard(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _passwordFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Change your password',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Signed in as ${widget.currentUser.email}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              if (_passwordError != null) ...[
                ErrorNotice(message: _passwordError!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('current-password'),
                controller: _currentPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Current password *',
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your current password.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('new-password'),
                controller: _newPasswordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'New password *'),
                validator: (value) {
                  if (value == null || value.length < 6) {
                    return 'Password must be at least 6 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('confirm-new-password'),
                controller: _confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm new password *',
                ),
                validator: (value) => value != _newPasswordController.text
                    ? 'Passwords do not match.'
                    : null,
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                key: const Key('change-password-button'),
                onPressed: _changingPassword ? null : _changePassword,
                icon: const Icon(Icons.lock_reset_rounded),
                label: Text(
                  _changingPassword ? 'Updating…' : 'Update password',
                ),
              ),
              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 8),
              Text(
                'Local-first storage',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Data is stored in pos_data.json on this device. '
                'The document schema is ready for a future MongoDB backend.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
