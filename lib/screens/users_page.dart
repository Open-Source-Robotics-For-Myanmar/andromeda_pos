import 'package:material_ui/material_ui.dart';

import '../auth/local_auth_service.dart';
import '../widgets/common_widgets.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({
    required this.authService,
    required this.currentUser,
    required this.onUsersChanged,
    super.key,
  });

  final LocalAuthService authService;
  final LocalUser currentUser;
  final VoidCallback onUsersChanged;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  Future<List<LocalUser>>? _future;

  @override
  void initState() {
    super.initState();
    _future = widget.authService.listUsers();
  }

  Future<void> _reload() async {
    setState(() => _future = widget.authService.listUsers());
    await _future;
  }

  Future<void> _edit([LocalUser? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _UserDialog(
        authService: widget.authService,
        existing: existing,
      ),
    );
    if (saved == true) {
      widget.onUsersChanged();
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LocalUser>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final users = snapshot.data!;
        final scheme = Theme.of(context).colorScheme;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PageHeading(
                    title: 'Users',
                    subtitle:
                        '${users.length} local cashier account'
                        '${users.length == 1 ? '' : 's'} · '
                        'Admin access controls settings and user management.',
                    actions: [
                      FilledButton.icon(
                        key: const Key('add-user-button'),
                        onPressed: () => _edit(),
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Add user'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Card(
                    elevation: 0,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var index = 0; index < users.length; index++)
                          Column(
                            children: [
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: users[index].isAdmin
                                      ? scheme.primaryContainer
                                      : scheme.secondaryContainer,
                                  child: Icon(
                                    users[index].isAdmin
                                        ? Icons.shield_outlined
                                        : Icons.person_outline_rounded,
                                    size: 20,
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        users[index].name,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    if (users[index].id ==
                                        widget.currentUser.id) ...[
                                      const SizedBox(width: 8),
                                      const InfoPill(label: 'You'),
                                    ],
                                  ],
                                ),
                                subtitle: Text(
                                  [
                                    users[index].email,
                                    users[index].isAdmin ? 'Owner' : 'Staff',
                                    if (users[index].phone.isNotEmpty)
                                      users[index].phone,
                                  ].join(' · '),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InfoPill(
                                      label: users[index].active
                                          ? 'Active'
                                          : 'Disabled',
                                      color: users[index].active
                                          ? Colors.green.shade700
                                          : scheme.error,
                                    ),
                                    IconButton(
                                      tooltip: 'Edit user',
                                      onPressed: () => _edit(users[index]),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                  ],
                                ),
                              ),
                              if (index < users.length - 1)
                                const Divider(height: 1),
                            ],
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UserDialog extends StatefulWidget {
  const _UserDialog({required this.authService, this.existing});

  final LocalAuthService authService;
  final LocalUser? existing;

  @override
  State<_UserDialog> createState() => _UserDialogState();
}

class _UserDialogState extends State<_UserDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  final _passwordController = TextEditingController();
  String _role = 'staff';
  bool _active = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _emailController = TextEditingController(text: existing?.email ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _role = existing?.role ?? 'staff';
    _active = existing?.active ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.existing == null) {
        await widget.authService.createUser(
          name: _nameController.text,
          email: _emailController.text,
          password: _passwordController.text,
          role: _role,
          phone: _phoneController.text,
        );
      } else {
        await widget.authService.updateUser(
          id: widget.existing!.id,
          name: _nameController.text,
          email: _emailController.text,
          role: _role,
          phone: _phoneController.text,
          active: _active,
          newPassword: _passwordController.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on LocalAuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save user: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500, maxHeight: 660),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? 'Edit user' : 'Add user',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_error != null) ...[
                          ErrorNotice(message: _error!),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          key: const Key('user-name'),
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Full name *',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Enter a name.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          key: const Key('user-email'),
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            labelText: 'Email *',
                          ),
                          validator: (value) {
                            final email = (value ?? '').trim();
                            final at = email.indexOf('@');
                            if (at <= 0 ||
                                at >= email.length - 1 ||
                                email.lastIndexOf('.') <= at + 1) {
                              return 'Enter a valid email address.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(labelText: 'Phone'),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _role,
                          decoration: const InputDecoration(labelText: 'Role'),
                          items: const [
                            DropdownMenuItem(
                              value: 'staff',
                              child: Text('Staff (cashier)'),
                            ),
                            DropdownMenuItem(
                              value: 'admin',
                              child: Text('Owner (admin)'),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _role = value ?? 'staff'),
                        ),
                        if (isEdit) ...[
                          const SizedBox(height: 6),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Account active'),
                            subtitle: const Text(
                              'Disabled accounts cannot sign in.',
                            ),
                            value: _active,
                            onChanged: (value) =>
                                setState(() => _active = value),
                          ),
                        ],
                        const SizedBox(height: 6),
                        TextFormField(
                          key: const Key('user-password'),
                          controller: _passwordController,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: isEdit
                                ? 'New password (optional)'
                                : 'Password *',
                            helperText: 'At least 6 characters',
                          ),
                          validator: (value) {
                            final password = value ?? '';
                            if (!isEdit && password.length < 6) {
                              return 'Password must be at least 6 characters.';
                            }
                            if (isEdit &&
                                password.isNotEmpty &&
                                password.length < 6) {
                              return 'Password must be at least 6 characters.';
                            }
                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('save-user-button'),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save user'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
