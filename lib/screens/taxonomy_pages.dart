import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../widgets/common_widgets.dart';

class _TaxonomyItem {
  const _TaxonomyItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.onEdit,
    required this.onDelete,
  });

  final String id;
  final String title;
  final String subtitle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
}

class _TaxonomyScaffold extends StatelessWidget {
  const _TaxonomyScaffold({
    required this.title,
    required this.subtitle,
    required this.addLabel,
    required this.emptyIcon,
    required this.emptyMessage,
    required this.items,
    required this.onAdd,
  });

  final String title;
  final String subtitle;
  final String addLabel;
  final IconData emptyIcon;
  final String emptyMessage;
  final List<_TaxonomyItem> items;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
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
                title: title,
                subtitle: subtitle,
                actions: [
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add_rounded),
                    label: Text(addLabel),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (items.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: EmptyHint(
                    icon: emptyIcon,
                    title: 'Nothing here yet',
                    message: emptyMessage,
                  ),
                )
              else
                Card(
                  elevation: 0,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (var index = 0; index < items.length; index++)
                        Column(
                          children: [
                            ListTile(
                              title: Text(
                                items[index].title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: items[index].subtitle.isEmpty
                                  ? null
                                  : Text(items[index].subtitle),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit',
                                    onPressed: items[index].onEdit,
                                    icon: const Icon(Icons.edit_outlined),
                                  ),
                                  IconButton(
                                    tooltip: 'Delete',
                                    onPressed: items[index].onDelete,
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      color: scheme.error,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (index < items.length - 1)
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
  }
}

// ---------------------------------------------------------------------------
// Categories
// ---------------------------------------------------------------------------

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({
    required this.service,
    required this.onDataChanged,
    super.key,
  });

  final PosService service;
  final VoidCallback onDataChanged;

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  Future<List<ProductCategory>>? _future;

  @override
  void initState() {
    super.initState();
    _future = widget.service.categories();
  }

  Future<void> _reload() async {
    setState(() => _future = widget.service.categories());
    await _future;
  }

  Future<void> _edit([ProductCategory? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _CategoryDialog(
        service: widget.service,
        existing: existing,
      ),
    );
    if (saved == true) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _delete(ProductCategory item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete category?',
      message: 'Delete "${item.name}"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await widget.service.deleteCategory(item.id);
      widget.onDataChanged();
      await _reload();
    } on PosException catch (error) {
      if (mounted) showPosSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProductCategory>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final items = snapshot.data!;
        return _TaxonomyScaffold(
          title: 'Categories',
          subtitle: '${items.length} product categories',
          addLabel: 'Add category',
          emptyIcon: Icons.category_outlined,
          emptyMessage: 'Create categories to group products in the catalogue.',
          onAdd: _edit,
          items: [
            for (final item in items)
              _TaxonomyItem(
                id: item.id,
                title: item.name,
                subtitle: item.note,
                onEdit: () => _edit(item),
                onDelete: () => _delete(item),
              ),
          ],
        );
      },
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({required this.service, this.existing});

  final PosService service;
  final ProductCategory? existing;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _noteController;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _noteController = TextEditingController(text: widget.existing?.note ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveCategory(
        existing: widget.existing,
        name: _nameController.text,
        note: _noteController.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add category' : 'Edit category'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorNotice(message: _error!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('category-name'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name *'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a category name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-category-button'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Brands
// ---------------------------------------------------------------------------

class BrandsPage extends StatefulWidget {
  const BrandsPage({
    required this.service,
    required this.onDataChanged,
    super.key,
  });

  final PosService service;
  final VoidCallback onDataChanged;

  @override
  State<BrandsPage> createState() => _BrandsPageState();
}

class _BrandsPageState extends State<BrandsPage> {
  Future<List<ProductBrand>>? _future;

  @override
  void initState() {
    super.initState();
    _future = widget.service.brands();
  }

  Future<void> _reload() async {
    setState(() => _future = widget.service.brands());
    await _future;
  }

  Future<void> _edit([ProductBrand? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _BrandDialog(
        service: widget.service,
        existing: existing,
      ),
    );
    if (saved == true) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _delete(ProductBrand item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete brand?',
      message: 'Delete "${item.name}"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await widget.service.deleteBrand(item.id);
      widget.onDataChanged();
      await _reload();
    } on PosException catch (error) {
      if (mounted) showPosSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProductBrand>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final items = snapshot.data!;
        return _TaxonomyScaffold(
          title: 'Brands',
          subtitle: '${items.length} product brands',
          addLabel: 'Add brand',
          emptyIcon: Icons.sell_outlined,
          emptyMessage: 'Add brands to tag products with their maker.',
          onAdd: _edit,
          items: [
            for (final item in items)
              _TaxonomyItem(
                id: item.id,
                title: item.name,
                subtitle: [
                  if (item.company.isNotEmpty) item.company,
                  if (item.note.isNotEmpty) item.note,
                ].join(' · '),
                onEdit: () => _edit(item),
                onDelete: () => _delete(item),
              ),
          ],
        );
      },
    );
  }
}

class _BrandDialog extends StatefulWidget {
  const _BrandDialog({required this.service, this.existing});

  final PosService service;
  final ProductBrand? existing;

  @override
  State<_BrandDialog> createState() => _BrandDialogState();
}

class _BrandDialogState extends State<_BrandDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _companyController;
  late final TextEditingController _noteController;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _companyController = TextEditingController(
      text: widget.existing?.company ?? '',
    );
    _noteController = TextEditingController(text: widget.existing?.note ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveBrand(
        existing: widget.existing,
        name: _nameController.text,
        company: _companyController.text,
        note: _noteController.text,
        photo: widget.existing?.photo ?? '',
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add brand' : 'Edit brand'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                ErrorNotice(message: _error!),
                const SizedBox(height: 12),
              ],
              TextFormField(
                key: const Key('brand-name'),
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name *'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a brand name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _companyController,
                decoration: const InputDecoration(labelText: 'Company'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('save-brand-button'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Suppliers
// ---------------------------------------------------------------------------

class SuppliersPage extends StatefulWidget {
  const SuppliersPage({
    required this.service,
    required this.onDataChanged,
    super.key,
  });

  final PosService service;
  final VoidCallback onDataChanged;

  @override
  State<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends State<SuppliersPage> {
  Future<List<ProductSupplier>>? _future;

  @override
  void initState() {
    super.initState();
    _future = widget.service.suppliers();
  }

  Future<void> _reload() async {
    setState(() => _future = widget.service.suppliers());
    await _future;
  }

  Future<void> _edit([ProductSupplier? existing]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _SupplierDialog(
        service: widget.service,
        existing: existing,
      ),
    );
    if (saved == true) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _delete(ProductSupplier item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete supplier?',
      message: 'Delete "${item.name}"?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await widget.service.deleteSupplier(item.id);
      widget.onDataChanged();
      await _reload();
    } on PosException catch (error) {
      if (mounted) showPosSnack(context, error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProductSupplier>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final items = snapshot.data!;
        return _TaxonomyScaffold(
          title: 'Suppliers',
          subtitle: '${items.length} suppliers',
          addLabel: 'Add supplier',
          emptyIcon: Icons.local_shipping_outlined,
          emptyMessage: 'Keep supplier contact details for reordering stock.',
          onAdd: _edit,
          items: [
            for (final item in items)
              _TaxonomyItem(
                id: item.id,
                title: item.name,
                subtitle: [
                  if (item.companyName.isNotEmpty) item.companyName,
                  if (item.phoneNumber.isNotEmpty) item.phoneNumber,
                  if (item.email.isNotEmpty) item.email,
                  if (item.address.isNotEmpty) item.address,
                ].join(' · '),
                onEdit: () => _edit(item),
                onDelete: () => _delete(item),
              ),
          ],
        );
      },
    );
  }
}

class _SupplierDialog extends StatefulWidget {
  const _SupplierDialog({required this.service, this.existing});

  final PosService service;
  final ProductSupplier? existing;

  @override
  State<_SupplierDialog> createState() => _SupplierDialogState();
}

class _SupplierDialogState extends State<_SupplierDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _companyController;
  late final TextEditingController _phoneController;
  late final TextEditingController _secondaryPhoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _emailController;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _companyController = TextEditingController(
      text: existing?.companyName ?? '',
    );
    _phoneController = TextEditingController(text: existing?.phoneNumber ?? '');
    _secondaryPhoneController = TextEditingController(
      text: existing?.secondaryPhoneNumber ?? '',
    );
    _addressController = TextEditingController(text: existing?.address ?? '');
    _emailController = TextEditingController(text: existing?.email ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _companyController.dispose();
    _phoneController.dispose();
    _secondaryPhoneController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.saveSupplier(
        existing: widget.existing,
        name: _nameController.text,
        companyName: _companyController.text,
        phoneNumber: _phoneController.text,
        secondaryPhoneNumber: _secondaryPhoneController.text,
        address: _addressController.text,
        email: _emailController.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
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
                      widget.existing == null
                          ? 'Add supplier'
                          : 'Edit supplier',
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
                          key: const Key('supplier-name'),
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Contact name *',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Enter a supplier name.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _companyController,
                          decoration: const InputDecoration(
                            labelText: 'Company',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Phone',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: _secondaryPhoneController,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Secondary phone',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _addressController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Address',
                          ),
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
                    key: const Key('save-supplier-button'),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save'),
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
