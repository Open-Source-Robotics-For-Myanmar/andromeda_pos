import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../data/product_media.dart';
import '../models/pos_models.dart';
import '../navigation.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';
import '../widgets/product_photo.dart';
import 'gallery_page.dart';

String _normalizeDigits(String input) => input.trim().replaceAllMapped(
  RegExp('[၀-၉]'),
  (m) => (m[0]!.codeUnitAt(0) - 0x1040).toString(),
);

double? _parsePrice(String input) {
  final digits = _normalizeDigits(input);
  if (digits.contains(',') &&
      !RegExp(r'^\d{1,3}(,\d{3})+(\.\d+)?$').hasMatch(digits)) {
    return null;
  }
  return double.tryParse(digits.replaceAll(',', ''));
}

class ProductsPage extends StatefulWidget {
  const ProductsPage({
    required this.service,
    required this.onDataChanged,
    this.media,
    this.initialFilter = StockFilter.all,
    super.key,
  });

  final StockFilter initialFilter;
  final PosService service;
  final VoidCallback onDataChanged;
  final ProductMedia? media;

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductData {
  const _ProductData({
    required this.products,
    required this.categories,
    required this.brands,
    required this.suppliers,
  });

  final List<Product> products;
  final List<ProductCategory> categories;
  final List<ProductBrand> brands;
  final List<ProductSupplier> suppliers;
}

class _ProductsPageState extends State<ProductsPage> {
  Future<_ProductData>? _future;
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  String? _categoryFilter;
  String? _brandFilter;
  late StockFilter _filter = widget.initialFilter;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<_ProductData> _load() async {
    final products = await widget.service.products();
    final categories = await widget.service.categories();
    final brands = await widget.service.brands();
    final suppliers = await widget.service.suppliers();
    return _ProductData(
      products: products,
      categories: categories,
      brands: brands,
      suppliers: suppliers,
    );
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _future = next;
    });
    await next;
  }

  Future<void> _addProduct(_ProductData data) async {
    final saved = await showDialog<Product>(
      context: context,
      builder: (context) => _ProductDialog(
        media: widget.media ?? productMedia,
        service: widget.service,
        categories: data.categories,
        brands: data.brands,
        suppliers: data.suppliers,
      ),
    );
    if (mounted && saved != null) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _editProduct(_ProductData data, Product product) async {
    final saved = await showDialog<Product>(
      context: context,
      builder: (context) => _ProductDialog(
        media: widget.media ?? productMedia,
        service: widget.service,
        categories: data.categories,
        brands: data.brands,
        suppliers: data.suppliers,
        existing: product,
      ),
    );
    if (mounted && saved != null) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _adjustStock(Product product) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _StockDialog(service: widget.service, product: product),
    );
    if (changed == true) {
      widget.onDataChanged();
      await _reload();
    }
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete product?',
      message:
          'Delete "${product.name}" and its stock movement history? '
          'Existing sales vouchers keep their saved item details.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await widget.service.deleteProduct(product.id);
      widget.onDataChanged();
      await _reload();
    } on PosException catch (error) {
      if (mounted) showPosSnack(context, error.message, error: true);
    }
  }

  Future<void> _showHistory(Product product) async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _StockHistoryDialog(service: widget.service, product: product),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProductData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final compact = useCompactLayout(context);
        final data = snapshot.data!;
        final query = _search.trim().toLowerCase();
        final filtered = data.products.where((product) {
          final matchesSearch =
              query.isEmpty ||
              product.name.toLowerCase().contains(query) ||
              product.description.toLowerCase().contains(query) ||
              product.unit.toLowerCase().contains(query);
          final matchesFilter = switch (_filter) {
            StockFilter.out => product.isOutOfStock,
            StockFilter.low => product.isLowStock,
            StockFilter.all => true,
          };
          return matchesSearch &&
              matchesFilter &&
              (_categoryFilter == null ||
                  product.categoryIds.contains(_categoryFilter)) &&
              (_brandFilter == null || product.brandId == _brandFilter);
        }).toList();
        final categoriesById = {
          for (final category in data.categories) category.id: category.name,
        };
        final brandsById = {
          for (final brand in data.brands) brand.id: brand.name,
        };

        String group(Product p) =>
            '${p.categoryIds.map((id) => categoriesById[id] ?? "Unassigned").join(", ")} → ${brandsById[p.brandId] ?? "Unassigned"}';
        filtered.sort((a, b) {
          final order = group(a).compareTo(group(b));
          return order == 0 ? a.name.compareTo(b.name) : order;
        });
        return RecordsPanel(
          maxWidth: 1280,
          header: [
            PageHeading(
              subtitle:
                  '${data.products.length} items · '
                  '${data.products.where((p) => p.isLowStock).length} low · '
                  '${data.products.where((p) => p.isOutOfStock).length} out of stock',
              actions: [
                FilledButton.icon(
                  key: const Key('add-product-button'),
                  onPressed: () => _addProduct(data),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add product'),
                ),
              ],
            ),
            SizedBox(height: compact ? 10 : 16),
            Wrap(
              spacing: compact ? 8 : 12,
              runSpacing: compact ? 6 : 8,
              children: [
                SizedBox(
                  width: compact ? 220 : 240,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Category'),
                    initialValue: _categoryFilter,
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All categories'),
                      ),
                      for (final c in data.categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setState(() {
                      _categoryFilter = v;
                      _brandFilter = null;
                    }),
                  ),
                ),
                SizedBox(
                  width: compact ? 220 : 240,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: ValueKey(_categoryFilter),
                    initialValue: _brandFilter,
                    decoration: const InputDecoration(labelText: 'Brand'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All brands'),
                      ),
                      for (final b in data.brands.where(
                        (b) =>
                            _categoryFilter == null ||
                            b.categoryId == _categoryFilter,
                      ))
                        DropdownMenuItem(value: b.id, child: Text(b.name)),
                    ],
                    onChanged: (v) => setState(() => _brandFilter = v),
                  ),
                ),
              ],
            ),
            SizedBox(height: compact ? 8 : 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final search = TextField(
                  key: const Key('product-search'),
                  controller: _searchController,
                  onChanged: (value) => setState(() => _search = value),
                  decoration: const InputDecoration(
                    hintText: 'Search products…',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                );
                final filters = Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _filter == StockFilter.all,
                      onSelected: (_) =>
                          setState(() => _filter = StockFilter.all),
                    ),
                    ChoiceChip(
                      label: const Text('Low stock'),
                      selected: _filter == StockFilter.low,
                      onSelected: (_) =>
                          setState(() => _filter = StockFilter.low),
                    ),
                    ChoiceChip(
                      label: const Text('Out of stock'),
                      selected: _filter == StockFilter.out,
                      onSelected: (_) =>
                          setState(() => _filter = StockFilter.out),
                    ),
                  ],
                );
                if (windowSizeClassForWidth(constraints.maxWidth) ==
                    WindowSizeClass.expanded) {
                  return Row(
                    children: [
                      Expanded(child: search),
                      SizedBox(width: compact ? 10 : 14),
                      filters,
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    search,
                    SizedBox(height: compact ? 7 : 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: filters,
                    ),
                  ],
                );
              },
            ),
            SizedBox(height: compact ? 10 : 16),
          ],
          body: RecordList(
            count: filtered.length,
            empty: const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: EmptyHint(
                icon: Icons.inventory_2_outlined,
                title: 'No products match',
                message: 'Add a product or adjust the search and stock filter.',
              ),
            ),
            builder: (context, index) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (index == 0 ||
                    group(filtered[index - 1]) != group(filtered[index]))
                  Padding(
                    padding: EdgeInsets.all(compact ? 8 : 12),
                    child: Text(
                      group(filtered[index]),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                _ProductRow(
                  media: widget.media ?? productMedia,
                  product: filtered[index],
                  brandName: brandsById[filtered[index].brandId] ?? '',
                  categoryNames: filtered[index].categoryIds
                      .map((id) => categoriesById[id])
                      .whereType<String>()
                      .toList(),
                  showDivider: index < filtered.length - 1,
                  onEdit: () => _editProduct(data, filtered[index]),
                  onStock: () => _adjustStock(filtered[index]),
                  onHistory: () => _showHistory(filtered[index]),
                  onDelete: () => _deleteProduct(filtered[index]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProductRow extends StatelessWidget {
  final ProductMedia media;
  const _ProductRow({
    required this.media,
    required this.product,
    required this.brandName,
    required this.categoryNames,
    required this.showDivider,
    required this.onEdit,
    required this.onStock,
    required this.onHistory,
    required this.onDelete,
  });

  final Product product;
  final String brandName;
  final List<String> categoryNames;
  final bool showDivider;
  final VoidCallback onEdit;
  final VoidCallback onStock;
  final VoidCallback onHistory;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final compact = useCompactLayout(context);
    final scheme = Theme.of(context).colorScheme;
    final stockColor = product.isOutOfStock
        ? scheme.error
        : product.isLowStock
        ? Colors.orange.shade800
        : scheme.primary;
    final subtitleParts = <String>[
      if (brandName.isNotEmpty) brandName,
      if (categoryNames.isNotEmpty) categoryNames.join(', '),
      if (product.description.isNotEmpty) product.description,
    ];
    final details = Row(
      children: [
        if (product.photo.isNotEmpty) ...[
          ProductPhoto(product.photo, size: compact ? 44 : 52, media: media),
          SizedBox(width: compact ? 8 : 12),
        ],
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (subtitleParts.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  subtitleParts.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCurrency(product.salePrice),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'Cost ${formatNumber(product.actualPrice)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
    final actions = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.end,
      children: [
        SizedBox(
          width: compact ? 96 : 110,
          child: InfoPill(
            label: '${product.totalStock} ${product.unit}',
            color: stockColor,
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Adjust stock',
          onPressed: onStock,
          icon: const Icon(Icons.swap_vert_rounded),
        ),
        IconButton(
          tooltip: 'Stock history',
          onPressed: onHistory,
          icon: const Icon(Icons.history_rounded),
        ),
        IconButton(
          tooltip: 'Edit product',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
        ),
        IconButton(
          tooltip: 'Delete product',
          onPressed: onDelete,
          icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
        ),
      ],
    );
    return Column(
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 12 : 16,
            vertical: compact ? 8 : 12,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (windowSizeClassForWidth(constraints.maxWidth) !=
                  WindowSizeClass.expanded) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    details,
                    SizedBox(height: compact ? 5 : 8),
                    actions,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: details),
                  SizedBox(width: compact ? 8 : 12),
                  actions,
                ],
              );
            },
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}

class _ProductDialog extends StatefulWidget {
  final ProductMedia media;
  const _ProductDialog({
    required this.media,
    required this.service,
    required this.categories,
    required this.brands,
    required this.suppliers,
    this.existing,
  });

  final PosService service;
  final List<ProductCategory> categories;
  final List<ProductBrand> brands;
  final List<ProductSupplier> suppliers;
  final Product? existing;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _actualPriceController;
  late final TextEditingController _salePriceController;
  late final TextEditingController _unitController;
  late final TextEditingController _stockController;
  late final TextEditingController _descriptionController;
  late String _photo;
  String _brandId = '';
  late Set<String> _categoryIds;
  late Set<String> _supplierIds;
  late List<ProductCategory> _categories;
  late List<ProductBrand> _brands;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _actualPriceController = TextEditingController(
      text: existing == null ? '' : formatNumber(existing.actualPrice),
    );
    _salePriceController = TextEditingController(
      text: existing == null ? '' : formatNumber(existing.salePrice),
    );
    _unitController = TextEditingController(text: existing?.unit ?? 'pcs');
    _stockController = TextEditingController();
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _photo = existing?.photo ?? '';
    _brandId = existing?.brandId ?? '';
    _categoryIds = {...?existing?.categoryIds};
    _supplierIds = {...?existing?.supplierIds};
    _categories = [...widget.categories];
    _brands = [...widget.brands];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _actualPriceController.dispose();
    _salePriceController.dispose();
    _unitController.dispose();
    _stockController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectPhoto({required bool capture}) async {
    final reference = await (capture ? takeProductPhoto : chooseProductPhoto)(
      context,
      widget.media,
    );
    if (mounted && reference != null) setState(() => _photo = reference);
  }

  Future<void> _addCategory() async {
    if (_saving) return;
    final category = await showDialog<ProductCategory>(
      context: context,
      builder: (context) => _InlineCreateDialog<ProductCategory>(
        title: 'Add category',
        label: 'Category name *',
        fieldKey: const Key('quick-category-name'),
        create: (name) => widget.service.saveCategory(name: name),
      ),
    );
    if (!mounted || category == null) return;
    setState(() {
      _categories = [..._categories, category]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _categoryIds = {category.id};
      _brandId = '';
    });
  }

  Future<void> _addBrand() async {
    if (_saving) return;
    final categoryId = _categoryIds.firstOrNull;
    if (categoryId == null) {
      setState(() => _error = 'Add or choose a category first.');
      return;
    }
    final brand = await showDialog<ProductBrand>(
      context: context,
      builder: (context) => _InlineCreateDialog<ProductBrand>(
        title: 'Add brand',
        label: 'Brand name *',
        fieldKey: const Key('quick-brand-name'),
        create: (name) =>
            widget.service.saveBrand(name: name, categoryId: categoryId),
      ),
    );
    if (!mounted || brand == null) return;
    setState(() {
      _brands = [..._brands, brand]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      _brandId = brand.id;
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await widget.service.saveProduct(
        existing: widget.existing,
        name: _nameController.text,
        actualPrice: _parsePrice(_actualPriceController.text)!,
        salePrice: _parsePrice(_salePriceController.text)!,
        unit: _unitController.text,
        description: _descriptionController.text,
        photo: _photo,
        brandId: _brandId,
        categoryIds: _categoryIds.toList(),
        supplierIds: _supplierIds.toList(),
        initialStock:
            int.tryParse(_normalizeDigits(_stockController.text)) ?? 0,
      );
      if (mounted) Navigator.of(context).pop(saved);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not save product: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = useCompactLayout(context);
    final isEdit = widget.existing != null;
    final categoryBrands = _brands
        .where((brand) => _categoryIds.contains(brand.categoryId))
        .toList();
    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 12,
        vertical: compact ? 8 : 24,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 640,
          maxHeight: compact ? MediaQuery.sizeOf(context).height - 20 : 780,
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? 16 : 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEdit ? 'Edit product' : 'Add product',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              SizedBox(height: compact ? 8 : 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          key: const Key('product-name'),
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'Product name *',
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Enter a product name.'
                              : null,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const Key('product-actual-price'),
                                controller: _actualPriceController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Cost price *',
                                ),
                                validator: _validatePrice,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                key: const Key('product-sale-price'),
                                controller: _salePriceController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  labelText: 'Sale price *',
                                ),
                                validator: _validatePrice,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                key: const Key('product-unit'),
                                controller: _unitController,
                                decoration: const InputDecoration(
                                  labelText: 'Unit *',
                                  hintText: 'pcs, kg, box…',
                                ),
                                validator: (value) =>
                                    value == null || value.trim().isEmpty
                                    ? 'Enter a unit.'
                                    : null,
                              ),
                            ),
                            if (!isEdit) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  key: const Key('product-initial-stock'),
                                  controller: _stockController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Opening stock',
                                  ),
                                  validator: (value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return null;
                                    }
                                    final parsed = int.tryParse(
                                      _normalizeDigits(value),
                                    );
                                    if (parsed == null || parsed < 0) {
                                      return 'Enter a valid quantity.';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey(
                                  'product-category-field-${_categoryIds.join()}',
                                ),
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  key: const Key('product-category'),
                                  initialValue: _categoryIds
                                      .where(
                                        (id) => _categories.any(
                                          (category) => category.id == id,
                                        ),
                                      )
                                      .firstOrNull,
                                  decoration: InputDecoration(
                                    labelText: 'Category *',
                                    hintText: _categories.isEmpty
                                        ? 'Add a category'
                                        : null,
                                  ),
                                  items: [
                                    for (final category in _categories)
                                      DropdownMenuItem(
                                        value: category.id,
                                        child: Text(
                                          category.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  validator: (value) => value == null
                                      ? 'Choose a category.'
                                      : null,
                                  onChanged: _categories.isEmpty
                                      ? null
                                      : (value) => setState(() {
                                          _categoryIds = {?value};
                                          _brandId = '';
                                        }),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              key: const Key('add-category-in-product'),
                              tooltip: 'Add category',
                              onPressed: _saving ? null : _addCategory,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: KeyedSubtree(
                                key: ValueKey(
                                  'product-brand-field-'
                                  '${_categoryIds.join()}-$_brandId',
                                ),
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  key: ValueKey(
                                    'product-brand-${_categoryIds.join()}',
                                  ),
                                  initialValue:
                                      _brands.any(
                                        (brand) =>
                                            brand.id == _brandId &&
                                            _categoryIds.contains(
                                              brand.categoryId,
                                            ),
                                      )
                                      ? _brandId
                                      : null,
                                  decoration: InputDecoration(
                                    labelText: 'Brand *',
                                    hintText: _categoryIds.isEmpty
                                        ? 'Choose a category first'
                                        : categoryBrands.isNotEmpty
                                        ? null
                                        : 'Add a brand',
                                  ),
                                  items: [
                                    for (final brand in categoryBrands)
                                      DropdownMenuItem(
                                        value: brand.id,
                                        child: Text(
                                          brand.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  validator: (value) => value == null
                                      ? 'Choose a brand in this category.'
                                      : null,
                                  onChanged: categoryBrands.isEmpty
                                      ? null
                                      : (value) => setState(
                                          () => _brandId = value ?? '',
                                        ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              key: const Key('add-brand-in-product'),
                              tooltip: 'Add brand',
                              onPressed: _saving || _categoryIds.isEmpty
                                  ? null
                                  : _addBrand,
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                        if (widget.suppliers.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            'Suppliers',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final supplier in widget.suppliers)
                                FilterChip(
                                  label: Text(supplier.name),
                                  selected: _supplierIds.contains(supplier.id),
                                  onSelected: (selected) => setState(() {
                                    if (selected) {
                                      _supplierIds.add(supplier.id);
                                    } else {
                                      _supplierIds.remove(supplier.id);
                                    }
                                  }),
                                ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _descriptionController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Description',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ProductPhoto(_photo, size: 64, media: widget.media),
                            OutlinedButton.icon(
                              key: const Key('product-gallery'),
                              onPressed: _saving
                                  ? null
                                  : () => _selectPhoto(capture: false),
                              icon: const Icon(Icons.photo_library_outlined),
                              label: const Text('Gallery'),
                            ),
                            OutlinedButton.icon(
                              key: const Key('product-camera'),
                              onPressed: _saving
                                  ? null
                                  : () => _selectPhoto(capture: true),
                              icon: const Icon(Icons.photo_camera_outlined),
                              label: const Text('Camera'),
                            ),
                            if (_photo.isNotEmpty)
                              IconButton(
                                tooltip: 'Remove photo',
                                onPressed: _saving
                                    ? null
                                    : () => setState(() => _photo = ''),
                                icon: const Icon(Icons.close),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_error != null) ErrorNotice(message: _error!),
              SizedBox(height: compact ? 8 : 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    key: const Key('save-product-button'),
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'Saving…' : 'Save product'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _validatePrice(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter a price.';
    }
    final parsed = _parsePrice(value);
    if (parsed == null || !parsed.isFinite || parsed < 0) {
      return 'Enter a valid price.';
    }
    return null;
  }
}

class _InlineCreateDialog<T> extends StatefulWidget {
  const _InlineCreateDialog({
    required this.title,
    required this.label,
    required this.fieldKey,
    required this.create,
  });

  final String title;
  final String label;
  final Key fieldKey;
  final Future<T> Function(String name) create;

  @override
  State<_InlineCreateDialog<T>> createState() => _InlineCreateDialogState<T>();
}

class _InlineCreateDialogState<T> extends State<_InlineCreateDialog<T>> {
  final _controller = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final created = await widget.create(name);
      if (mounted) Navigator.of(context).pop(created);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not create: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: SizedBox(
      width: 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: widget.fieldKey,
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(labelText: widget.label),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            ErrorNotice(message: _error!),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('save-inline-entity'),
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving…' : 'Add'),
      ),
    ],
  );
}

class _StockDialog extends StatefulWidget {
  const _StockDialog({required this.service, required this.product});

  final PosService service;
  final Product product;

  @override
  State<_StockDialog> createState() => _StockDialogState();
}

class _StockDialogState extends State<_StockDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _noteController = TextEditingController();
  String _movementType = 'stock_in';
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _quantityController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.service.adjustStock(
        productId: widget.product.id,
        movementType: _movementType,
        quantity: int.parse(_normalizeDigits(_quantityController.text)),
        note: _noteController.text,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PosException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not update stock: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    return AlertDialog(
      scrollable: true,
      title: Text('Adjust stock · ${product.name}'),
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
              Text(
                'Current stock: ${product.totalStock} ${product.unit}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'stock_in', label: Text('Stock in')),
                  ButtonSegment(value: 'stock_out', label: Text('Stock out')),
                  ButtonSegment(value: 'return', label: Text('Return')),
                ],
                selected: {_movementType},
                onSelectionChanged: (selection) =>
                    setState(() => _movementType = selection.first),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('stock-quantity'),
                controller: _quantityController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Quantity (${product.unit}) *',
                ),
                validator: (value) {
                  final parsed = int.tryParse(_normalizeDigits(value ?? ''));
                  if (parsed == null || parsed <= 0) {
                    return 'Enter a quantity greater than zero.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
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
          key: const Key('save-stock-button'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Update stock'),
        ),
      ],
    );
  }
}

class _StockHistoryDialog extends StatelessWidget {
  const _StockHistoryDialog({required this.service, required this.product});

  final PosService service;
  final Product product;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Stock history · ${product.name}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: FutureBuilder<List<StockMovement>>(
                  future: service.stockMovements(productId: product.id),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) return const LoadingView();
                    final movements = snapshot.data!;
                    if (movements.isEmpty) {
                      return const EmptyHint(
                        icon: Icons.history_rounded,
                        title: 'No stock movements yet',
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: movements.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final movement = movements[index];
                        final inbound = movement.movementType != 'stock_out';
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            inbound
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: inbound
                                ? Colors.green.shade700
                                : Theme.of(context).colorScheme.error,
                          ),
                          title: Text(
                            '${inbound ? '+' : '-'}${movement.quantity} '
                            '${product.unit} · '
                            '${movement.movementType.replaceAll('_', ' ')}',
                          ),
                          subtitle: Text(
                            [
                              formatShortDateTime(movement.createdAt),
                              if (movement.note.isNotEmpty) movement.note,
                            ].join(' · '),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
