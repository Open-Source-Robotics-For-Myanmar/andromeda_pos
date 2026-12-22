import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';
import '../widgets/product_photo.dart';
import '../widgets/receipt_dialog.dart';

class CashierPage extends StatefulWidget {
  const CashierPage({
    required this.service,
    required this.onDataChanged,
    super.key,
  });

  final PosService service;
  final VoidCallback onDataChanged;

  @override
  State<CashierPage> createState() => _CashierPageState();
}

class _CashierData {
  const _CashierData({required this.products, required this.categories});

  final List<Product> products;
  final List<ProductCategory> categories;
}

class _CashierPageState extends State<CashierPage> {
  Future<_CashierData>? _future;
  final Map<String, int> _cart = <String, int>{};
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  String? _categoryId;
  String _paymentType = 'Cash';
  String? _selectedId;
  String? _quantityDraft;
  bool _checkingOut = false;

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

  Future<_CashierData> _load() async {
    final products = await widget.service.products();
    final categories = await widget.service.categories();
    return _CashierData(products: products, categories: categories);
  }

  void _addToCart(Product product) {
    if (_checkingOut) return;
    FocusScope.of(context).unfocus();
    if (product.totalStock <= 0) {
      showPosSnack(context, '${product.name} is out of stock.', error: true);
      return;
    }
    final current = _cart[product.id] ?? 0;
    if (current >= product.totalStock) {
      showPosSnack(
        context,
        'Only ${product.totalStock} ${product.unit} of ${product.name} available.',
        error: true,
      );
      return;
    }
    setState(() {
      _cart[product.id] = current + 1;
      _selectedId = product.id;
      _quantityDraft = null;
    });
  }

  void _setQuantity(Product product, int quantity) {
    if (_checkingOut) return;
    setState(() {
      _quantityDraft = null;
      _selectedId = product.id;
      if (quantity <= 0) {
        _cart.remove(product.id);
        _selectedId = _cart.keys.lastOrNull;
      } else if (quantity > product.totalStock) {
        _cart[product.id] = product.totalStock;
      } else {
        _cart[product.id] = quantity;
      }
    });
  }

  void _selectProduct(String id) {
    FocusScope.of(context).unfocus();
    setState(() {
      _selectedId = id;
      _quantityDraft = null;
    });
  }

  void _numberKey(String key) {
    if (_checkingOut || _selectedId == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      final current = _quantityDraft ?? '${_cart[_selectedId] ?? 0}';
      if (key == 'clear') {
        _quantityDraft = '';
      } else if (key == 'backspace') {
        _quantityDraft = current.isEmpty
            ? ''
            : current.substring(0, current.length - 1);
      } else {
        final previous = _quantityDraft ?? '';
        if (previous.length >= 9) return;
        _quantityDraft = previous == '0' ? key : previous + key;
      }
    });
  }

  Future<void> _checkout(List<Product> products) async {
    if (_checkingOut || _quantityDraft != null) return;
    if (_cart.isEmpty) {
      showPosSnack(
        context,
        'Add at least one product before checkout.',
        error: true,
      );
      return;
    }
    setState(() => _checkingOut = true);
    try {
      final sale = await widget.service.checkout(
        lines: _cart.entries
            .map(
              (entry) => CartLine(productId: entry.key, quantity: entry.value),
            )
            .toList(),
        paymentType: _paymentType,
      );
      final items = await widget.service.saleItems(sale.id);
      final setting = await widget.service.setting();
      widget.onDataChanged();
      if (!mounted) return;
      setState(() {
        _cart.clear();
        _selectedId = null;
        _quantityDraft = null;
        _checkingOut = false;
        _future = _load();
      });
      await showReceiptDialog(
        context,
        sale: sale,
        items: items,
        setting: setting,
      );
    } on PosException catch (error) {
      if (mounted) showPosSnack(context, error.message, error: true);
      if (mounted) {
        setState(() {
          _future = _load();
        });
      }
    } catch (error) {
      if (mounted) {
        showPosSnack(context, 'Checkout failed: $error', error: true);
      }
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_CashierData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ErrorNotice(message: snapshot.error.toString()),
          );
        }
        if (!snapshot.hasData) return const LoadingView();
        final data = snapshot.data!;
        final productsById = {
          for (final product in data.products) product.id: product,
        };
        // Drop cart references to products that were deleted elsewhere.
        _cart.removeWhere((id, _) => !productsById.containsKey(id));
        if (!_cart.containsKey(_selectedId)) {
          _selectedId = _cart.keys.lastOrNull;
          _quantityDraft = null;
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final compact = useCompactLayout(context);
            final wide = constraints.maxWidth >= 900;
            final groupedSalePanel = wide;
            final catalog = _buildCatalog(context, data);
            final cart = _buildCart(
              context,
              productsById,
              compactPos: groupedSalePanel,
            );
            final numberPad = _buildNumberPad(
              context,
              productsById,
              compactPos: groupedSalePanel,
            );
            if (!wide) {
              return DefaultTabController(
                length: 3,
                child: Column(
                  children: [
                    TabBar(
                      tabs: [
                        const Tab(text: 'Products'),
                        const Tab(text: 'Quantity'),
                        Tab(
                          text:
                              'Current order (${_cart.values.fold<int>(0, (a, b) => a + b)})',
                        ),
                      ],
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: TabBarView(children: [catalog, numberPad, cart]),
                      ),
                    ),
                  ],
                ),
              );
            }
            if (groupedSalePanel) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 7,
                    child: Padding(
                      key: const Key('pos-catalog-panel'),
                      padding: const EdgeInsets.all(8),
                      child: catalog,
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 8, 8, 8),
                      child: Column(
                        children: [
                          Expanded(
                            flex: 5,
                            child: Padding(
                              key: const Key('pos-order-panel'),
                              padding: const EdgeInsets.only(bottom: 4),
                              child: cart,
                            ),
                          ),
                          Expanded(
                            flex: 5,
                            child: Padding(
                              key: const Key('pos-number-panel'),
                              padding: const EdgeInsets.only(top: 4),
                              child: numberPad,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: Padding(
                    key: const Key('pos-catalog-panel'),
                    padding: EdgeInsets.all(compact ? 8 : 10),
                    child: catalog,
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    key: const Key('pos-order-panel'),
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 8 : 10,
                      horizontal: 4,
                    ),
                    child: cart,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    key: const Key('pos-number-panel'),
                    padding: EdgeInsets.all(compact ? 8 : 10),
                    child: numberPad,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCatalog(BuildContext context, _CashierData data) {
    final compact = useCompactLayout(context);
    final query = _search.trim().toLowerCase();
    final filtered = data.products.where((product) {
      final matchesSearch =
          query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query);
      final matchesCategory =
          _categoryId == null || product.categoryIds.contains(_categoryId);
      return matchesSearch && matchesCategory;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeading(
          subtitle:
              '${data.products.length} products · '
              '${data.products.where((p) => p.totalStock > 0).length} available',
        ),
        SizedBox(height: compact ? 8 : 14),
        TextField(
          key: const Key('cashier-search'),
          controller: _searchController,
          onChanged: (value) => setState(() => _search = value),
          decoration: InputDecoration(
            hintText: 'Search products…',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _search = '');
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
        ),
        if (data.categories.isNotEmpty) ...[
          SizedBox(height: compact ? 6 : 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: EdgeInsets.only(right: compact ? 6 : 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _categoryId == null,
                    onSelected: (_) => setState(() => _categoryId = null),
                  ),
                ),
                for (final category in data.categories)
                  Padding(
                    padding: EdgeInsets.only(right: compact ? 6 : 8),
                    child: ChoiceChip(
                      label: Text(category.name),
                      selected: _categoryId == category.id,
                      onSelected: (_) => setState(
                        () => _categoryId = _categoryId == category.id
                            ? null
                            : category.id,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        SizedBox(height: compact ? 8 : 14),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyHint(
                  icon: Icons.inventory_2_outlined,
                  title: 'No products found',
                  message: 'Add products from the Products section or adjust your filter.',
                )
              : GridView.builder(
                  key: const Key('cashier-product-grid'),
                  padding: EdgeInsets.only(bottom: compact ? 8 : 12),
                  itemCount: filtered.length,
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: compact ? 210 : 230,
                    mainAxisExtent: compact ? 126 : 146,
                    crossAxisSpacing: compact ? 10 : 12,
                    mainAxisSpacing: compact ? 10 : 12,
                  ),
                  itemBuilder: (context, index) {
                    final product = filtered[index];
                    final inCart = _cart[product.id] ?? 0;
                    return _ProductTile(
                      product: product,
                      inCart: inCart,
                      onTap: () => _addToCart(product),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildNumberPad(
    BuildContext context,
    Map<String, Product> products, {
    bool compactPos = false,
  }) {
    final compact = useCompactLayout(context);
    final product = products[_selectedId];
    final text = _quantityDraft ?? '${_cart[_selectedId] ?? 0}';
    final quantity = int.tryParse(text);
    final valid =
        product != null && quantity != null && quantity <= product.totalStock;
    if (compactPos) {
      return _buildGroupedNumberPad(
        context,
        products,
        product: product,
        text: text,
        quantity: quantity,
        valid: valid,
        compact: compact,
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(compact ? 6 : 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Quantity',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  SizedBox(height: compact ? 4 : 8),
                  Text(
                    product?.name ?? 'Select an item in the order',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (product != null)
                    Text(
                      'Available · ${product.totalStock} ${product.unit}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  SizedBox(height: compact ? 6 : 10),
                  Container(
                    padding: EdgeInsets.all(compact ? 6 : 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      text.isEmpty ? '—' : text,
                      key: const Key('quantity-display'),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: compact ? 24 : 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 5 : 8),
                  for (final row in const [
                    ['7', '8', '9'],
                    ['4', '5', '6'],
                    ['1', '2', '3'],
                    ['clear', '0', 'backspace'],
                  ]) ...[
                    Row(
                      children: [
                        for (final key in row)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(2),
                              child: OutlinedButton(
                                key: Key('quantity-$key'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: Size(0, compact ? 44 : 48),
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: product == null || _checkingOut
                                    ? null
                                    : () => _numberKey(key),
                                child: key == 'backspace'
                                    ? const Icon(
                                        Icons.backspace_outlined,
                                        size: 19,
                                      )
                                    : Text(
                                        key == 'clear' ? 'C' : key,
                                        style: TextStyle(
                                          fontSize: compact ? 18 : 20,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  if (_quantityDraft != null && !valid)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        quantity == null
                            ? 'Enter a quantity.'
                            : 'Quantity exceeds available stock.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  SizedBox(height: compact ? 5 : 8),
                  FilledButton(
                    key: const Key('apply-quantity'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    onPressed: !valid || _quantityDraft == null || _checkingOut
                        ? null
                        : () => _setQuantity(product, quantity),
                    child: Text(
                      quantity == 0 ? 'Remove item' : 'Set quantity',
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (_quantityDraft != null)
                    TextButton(
                      onPressed: _checkingOut
                          ? null
                          : () => setState(() => _quantityDraft = null),
                      child: const Text('Cancel'),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGroupedNumberPad(
    BuildContext context,
    Map<String, Product> products, {
    required Product? product,
    required String text,
    required int? quantity,
    required bool valid,
    required bool compact,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final canSetQuantity =
        product != null && quantity != null && valid && _quantityDraft != null;
    final canCheckout =
        !_checkingOut && _cart.isNotEmpty && _quantityDraft == null;
    return Card(
      key: const Key('pos-grouped-keypad'),
      margin: EdgeInsets.zero,
      elevation: 0,
      child: Padding(
        padding: EdgeInsets.all(compact ? 6 : 8),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    product?.name ?? 'Select a product',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: compact ? null : 15,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 42),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    key: const Key('quantity-display'),
                    text.isEmpty ? '—' : text,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: compact ? 17 : 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (_quantityDraft != null && !valid)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  quantity == null
                      ? 'Enter a quantity.'
                      : 'Quantity exceeds available stock.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.error,
                    fontSize: compact ? 11 : 13,
                  ),
                ),
              ),
            SizedBox(height: compact ? 3 : 6),
            for (final row in const [
              ['7', '8', '9'],
              ['4', '5', '6'],
              ['1', '2', '3'],
              ['clear', '0', 'backspace'],
            ])
              SizedBox(
                height: compact ? 36 : 48,
                child: Row(
                  children: [
                    for (final key in row)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(1),
                          child: OutlinedButton(
                            key: Key('quantity-$key'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.zero,
                              fixedSize: Size.fromHeight(compact ? 36 : 48),
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: product == null || _checkingOut
                                ? null
                                : () => _numberKey(key),
                            child: key == 'backspace'
                                ? Icon(
                                    Icons.backspace_outlined,
                                    size: compact ? 17 : 20,
                                  )
                                : Text(
                                    key == 'clear' ? 'C' : key,
                                    style: TextStyle(
                                      fontSize: compact ? 16 : 20,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            SizedBox(height: compact ? 3 : 6),
            SizedBox(
              height: compact ? 38 : 48,
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: const Key('apply-quantity'),
                      style: FilledButton.styleFrom(
                        minimumSize: Size.zero,
                        fixedSize: Size.fromHeight(compact ? 38 : 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: !canSetQuantity
                          ? null
                          : () => _setQuantity(product, quantity),
                      child: const Text(
                        'Set qty',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('checkout-button'),
                      style: FilledButton.styleFrom(
                        minimumSize: Size.zero,
                        fixedSize: Size.fromHeight(compact ? 38 : 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: canCheckout
                          ? () => _checkout(products.values.toList())
                          : null,
                      icon: Icon(
                        Icons.payment_outlined,
                        size: compact ? 16 : 20,
                      ),
                      label: const Text(
                        'Payment',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCart(
    BuildContext context,
    Map<String, Product> productsById, {
    bool compactPos = false,
  }) {
    final entries = _cart.entries
        .where((e) => productsById.containsKey(e.key))
        .toList();
    final subtotal = entries.fold<double>(
      0,
      (sum, e) => sum + productsById[e.key]!.salePrice * e.value,
    );
    final count = entries.fold<int>(0, (sum, e) => sum + e.value);
    final compact = useCompactLayout(context);
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(compact ? 8 : 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Current order',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text('$count items'),
                if (entries.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear cart',
                    onPressed: _checkingOut
                        ? null
                        : () => setState(() {
                            _cart.clear();
                            _selectedId = null;
                            _quantityDraft = null;
                          }),
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
              ],
            ),
            SizedBox(height: compact ? 4 : 8),
            Expanded(
              child: entries.isEmpty
                  ? compactPos
                        ? const Center(
                            child: Text(
                              'Tap a product to add it to this sale.',
                              textAlign: TextAlign.center,
                            ),
                          )
                        : const EmptyHint(
                            icon: Icons.shopping_cart_outlined,
                            title: 'Cart is empty',
                            message: 'Tap a product to add it to this sale.',
                          )
                  : ListView.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final product = productsById[entry.key]!;
                        if (compactPos) {
                          return _GroupedOrderItem(
                            product: product,
                            quantity: entry.value,
                            selected: _selectedId == product.id,
                            enabled: !_checkingOut,
                            dense: compact,
                            onSelect: () => _selectProduct(product.id),
                            onDecrease: () =>
                                _setQuantity(product, entry.value - 1),
                            onIncrease: () =>
                                _setQuantity(product, entry.value + 1),
                          );
                        }
                        return Material(
                          color: _selectedId == product.id
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            key: Key('order-item-${product.id}'),
                            onTap: _checkingOut
                                ? null
                                : () => _selectProduct(product.id),
                            child: Padding(
                              padding: EdgeInsets.all(compact ? 6 : 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    product.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${formatNumber(product.salePrice)} × ${entry.value} = ${formatCurrency(product.salePrice * entry.value)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      IconButton(
                                        tooltip: 'Decrease quantity',
                                        onPressed: _checkingOut
                                            ? null
                                            : () => _setQuantity(
                                                product,
                                                entry.value - 1,
                                              ),
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                        ),
                                      ),
                                      Flexible(
                                        child: TextButton(
                                          key: Key(
                                            'order-quantity-${product.id}',
                                          ),
                                          onPressed: _checkingOut
                                              ? null
                                              : () =>
                                                    _selectProduct(product.id),
                                          child: Text(
                                            '${entry.value}',
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Increase quantity',
                                        onPressed: _checkingOut
                                            ? null
                                            : () => _setQuantity(
                                                product,
                                                entry.value + 1,
                                              ),
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
            const Divider(),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                const Text('Subtotal'),
                Text(
                  formatCurrency(subtotal),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            SizedBox(height: compact ? 4 : 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _paymentType,
              decoration: const InputDecoration(labelText: 'Payment'),
              items: [
                for (final type in ['Cash', 'Card', 'Mobile'])
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              onChanged: _checkingOut
                  ? null
                  : (v) => setState(() => _paymentType = v!),
            ),
            if (!compactPos) ...[
              SizedBox(height: compact ? 4 : 8),
              FilledButton.icon(
                key: const Key('checkout-button'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed:
                    _checkingOut || entries.isEmpty || _quantityDraft != null
                    ? null
                    : () => _checkout(productsById.values.toList()),
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _checkingOut ? 'Processing…' : 'Checkout',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _GroupedOrderItem extends StatelessWidget {
  const _GroupedOrderItem({
    required this.product,
    required this.quantity,
    required this.selected,
    required this.enabled,
    required this.dense,
    required this.onSelect,
    required this.onDecrease,
    required this.onIncrease,
  });

  final Product product;
  final int quantity;
  final bool selected;
  final bool enabled;
  final bool dense;
  final VoidCallback onSelect;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: selected ? scheme.primaryContainer : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: Key('order-item-${product.id}'),
        onTap: enabled ? onSelect : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: dense ? 6 : 10,
            vertical: dense ? 3 : 7,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: dense ? 13 : 15,
                      ),
                    ),
                    Text(
                      '${formatCurrency(product.salePrice)} × $quantity',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: dense ? 11 : 13,
                      ),
                    ),
                  ],
                ),
              ),
              _quantityControl(
                context,
                tooltip: 'Decrease quantity',
                icon: Icons.remove,
                onPressed: enabled ? onDecrease : null,
                dense: dense,
              ),
              SizedBox(
                width: dense ? 30 : 38,
                child: TextButton(
                  key: Key('order-quantity-${product.id}'),
                  onPressed: enabled ? onSelect : null,
                  style: TextButton.styleFrom(
                    minimumSize: Size(dense ? 30 : 38, dense ? 32 : 40),
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text('$quantity'),
                ),
              ),
              _quantityControl(
                context,
                tooltip: 'Increase quantity',
                icon: Icons.add,
                onPressed: enabled ? onIncrease : null,
                dense: dense,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quantityControl(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    required bool dense,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    constraints: BoxConstraints.tightFor(
      width: dense ? 30 : 40,
      height: dense ? 32 : 40,
    ),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    iconSize: dense ? 17 : 20,
    icon: Icon(icon),
  );
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({
    required this.product,
    required this.inCart,
    required this.onTap,
  });

  final Product product;
  final int inCart;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final compact = useCompactLayout(context);
    final scheme = Theme.of(context).colorScheme;
    final disabled = product.totalStock <= 0;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 8 : 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (product.photo.isNotEmpty) ...[
                    ProductPhoto(product.photo, size: 40),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (inCart > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$inCart',
                        style: TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                formatCurrency(product.salePrice),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: scheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                disabled
                    ? 'Out of stock'
                    : '${product.totalStock} ${product.unit} in stock',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: disabled
                      ? scheme.error
                      : product.isLowStock
                      ? Colors.orange.shade800
                      : scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
