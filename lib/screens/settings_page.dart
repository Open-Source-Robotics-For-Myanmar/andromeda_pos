import 'package:material_ui/material_ui.dart';

import '../auth/local_auth_service.dart';
import '../data/backup_service.dart';
import '../data/pos_service.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';
import '../widgets/floating_keyboard.dart';
import '../widgets/backup_card.dart';
import '../widgets/printer_card.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    required this.service,
    required this.authService,
    required this.currentUser,
    required this.onDataChanged,
    this.backups,
    required this.onRestored,
    this.darkTheme = false,
    this.onDarkThemeChanged,
    super.key,
  });

  final VoidCallback onRestored;
  final BackupService? backups;
  final PosService service;
  final LocalAuthService authService;
  final LocalUser currentUser;
  final VoidCallback onDataChanged;
  final bool darkTheme;
  final ValueChanged<bool>? onDarkThemeChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _settingsFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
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
    if (widget.currentUser.isAdmin) {
      _load();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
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
    if (!widget.currentUser.isAdmin) return;
    if (!_settingsFormKey.currentState!.validate()) return;
    setState(() {
      _savingSettings = true;
      _settingsError = null;
    });
    try {
      await widget.service.saveSetting(
        name: _nameController.text,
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
          _passwordError = error.message == LocalAuthService.invalidCredentials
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

  Future<void> _factoryReset() async {
    if (!widget.currentUser.isAdmin) return;
    final passwordController = TextEditingController();
    ModalRoute<bool>? resetDialogRoute;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        resetDialogRoute = ModalRoute.of<bool>(dialogContext);
        var submitting = false;
        String? error;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              final password = passwordController.text;
              if (password.isEmpty) {
                setDialogState(() => error = 'Enter your admin password.');
                return;
              }
              setDialogState(() {
                submitting = true;
                error = null;
              });
              try {
                await widget.authService.factoryReset(
                  adminUserId: widget.currentUser.id,
                  password: password,
                );
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext, true);
                }
              } on LocalAuthException catch (exception) {
                if (dialogContext.mounted) {
                  setDialogState(() {
                    error =
                        exception.message == LocalAuthService.invalidCredentials
                        ? 'Admin password is incorrect.'
                        : exception.message;
                    submitting = false;
                  });
                }
              } catch (exception) {
                if (dialogContext.mounted) {
                  setDialogState(() {
                    error = 'Could not reset database: $exception';
                    submitting = false;
                  });
                }
              }
            }

            return AlertDialog(
              title: const Text('Factory data reset'),
              content: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'This permanently deletes all products, stock, sales, '
                      'expenses, settings and other records, as well as all '
                      'staff accounts. Only your admin account will remain. '
                      'This cannot be undone.',
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      key: const Key('factory-reset-password'),
                      controller: passwordController,
                      obscureText: true,
                      autofocus: true,
                      onSubmitted: (_) {
                        if (!submitting) submit();
                      },
                      decoration: const InputDecoration(
                        labelText: 'Admin password',
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      ErrorNotice(message: error!),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting
                      ? null
                      : () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  key: const Key('confirm-factory-reset'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: submitting ? null : submit,
                  child: Text(submitting ? 'Deleting…' : 'Delete all data'),
                ),
              ],
            );
          },
        );
      },
    );
    await resetDialogRoute?.completed;
    passwordController.dispose();
    if (confirmed == true && mounted) {
      FocusManager.instance.primaryFocus?.unfocus();
      widget.onRestored();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    final compact = useCompactLayout(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        compact ? 16 : 20,
        compact ? 10 : 22,
        compact ? 16 : 20,
        compact ? 18 : 36,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide =
                  windowSizeClassForWidth(constraints.maxWidth) ==
                  WindowSizeClass.expanded;
              final keyboard = FloatingKeyboardHost.enabledOf(context);
              final backups = widget.backups;
              final isAdmin = widget.currentUser.isAdmin;
              final backupCard = backups == null
                  ? null
                  : BackupCard(
                      service: backups,
                      onRestored: isAdmin ? widget.onRestored : null,
                    );
              final printerCard = isAdmin ? const PrinterCard() : null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    elevation: 0,
                    child: SwitchListTile(
                      key: const Key('dark-theme-toggle'),
                      secondary: Icon(
                        widget.darkTheme
                            ? Icons.dark_mode_outlined
                            : Icons.light_mode_outlined,
                      ),
                      title: const Text('Dark theme'),
                      subtitle: const Text(
                        'Use a dark color scheme on this device.',
                      ),
                      value: widget.darkTheme,
                      onChanged: widget.onDarkThemeChanged,
                    ),
                  ),
                  SizedBox(height: compact ? 10 : 14),
                  if (keyboard != null) ...[
                    Card(
                      elevation: 0,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: keyboard,
                        builder: (context, enabled, _) => SwitchListTile(
                          key: const Key('keyboard-enabled'),
                          secondary: const Icon(Icons.keyboard_outlined),
                          title: const Text('On-screen keyboard'),
                          subtitle: const Text(
                            'Turn off when using a physical keyboard. Applies to sign-in too.',
                          ),
                          value: enabled,
                          onChanged: (value) {
                            FocusScope.of(context).unfocus();
                            keyboard.value = value;
                          },
                        ),
                      ),
                    ),
                    SizedBox(height: compact ? 10 : 14),
                  ],
                  if (backupCard != null || printerCard != null) ...[
                    if (wide && backupCard != null && printerCard != null)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: backupCard),
                          SizedBox(width: compact ? 12 : 18),
                          Expanded(child: printerCard),
                        ],
                      )
                    else ...[
                      ?backupCard,
                      if (backupCard != null && printerCard != null)
                        SizedBox(height: compact ? 10 : 14),
                      ?printerCard,
                    ],
                    SizedBox(height: compact ? 10 : 14),
                  ],
                  if (!widget.currentUser.isAdmin)
                    _buildPasswordCard(context)
                  else if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: _buildStoreCard(context)),
                        SizedBox(width: compact ? 12 : 18),
                        Expanded(flex: 2, child: _buildPasswordCard(context)),
                      ],
                    )
                  else ...[
                    _buildStoreCard(context),
                    SizedBox(height: compact ? 12 : 18),
                    _buildPasswordCard(context),
                  ],
                  if (isAdmin) ...[
                    SizedBox(height: compact ? 12 : 18),
                    _buildFactoryResetCard(context),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFactoryResetCard(BuildContext context) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: adaptiveCardPadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Factory data reset',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Delete all database records and staff accounts. Your admin '
              'account will be kept. This action cannot be undone.',
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: const Key('factory-reset-button'),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                ),
                onPressed: _factoryReset,
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Factory data reset'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoreCard(BuildContext context) {
    final compact = useCompactLayout(context);
    return Card(
      elevation: 0,
      child: Padding(
        padding: adaptiveCardPadding(context),
        child: Form(
          key: _settingsFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Store profile',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Shown on receipts and around the cashier screen.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              SizedBox(height: compact ? 10 : 16),
              if (_settingsError != null) ...[
                ErrorNotice(message: _settingsError!),
                SizedBox(height: compact ? 8 : 12),
              ],
              TextFormField(
                key: const Key('setting-name'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Store name *'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a store name.'
                    : null,
              ),
              SizedBox(height: compact ? 8 : 12),
              TextFormField(
                key: const Key('setting-phone'),
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              SizedBox(height: compact ? 8 : 12),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              SizedBox(height: compact ? 8 : 12),
              TextFormField(
                key: const Key('setting-marquee'),
                controller: _marqueeController,
                decoration: const InputDecoration(
                  labelText: 'Header scrolling message',
                  helperText: 'Leave blank to turn off the message.',
                ),
              ),
              SizedBox(height: compact ? 12 : 18),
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
    final compact = useCompactLayout(context);
    return Card(
      elevation: 0,
      child: Padding(
        padding: adaptiveCardPadding(context),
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
              SizedBox(height: compact ? 10 : 16),
              if (_passwordError != null) ...[
                ErrorNotice(message: _passwordError!),
                SizedBox(height: compact ? 8 : 12),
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
              SizedBox(height: compact ? 8 : 12),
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
              SizedBox(height: compact ? 8 : 12),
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
              SizedBox(height: compact ? 12 : 18),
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
                'Data is stored locally on this device. '
                'Back up regularly to protect your records.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
