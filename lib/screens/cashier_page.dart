import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';
import '../widgets/product_photo.dart';
import '../widgets/receipt_dialog.dart';
import '../widgets/slide_checkout.dart';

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
  final TextEditingController _quantityController = TextEditingController();
  final FocusNode _quantityFocusNode = FocusNode(
    debugLabel: 'pos-sale-quantity',
  );
  String _search = '';
  String? _categoryId;
  String _paymentType = 'Cash';
  String? _selectedId;
  bool _quantityOpen = false;
  String? _quantityError;
  bool _checkingOut = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _quantityController.dispose();
    _quantityFocusNode.dispose();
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
    });
  }

  void _setQuantity(Product product, int quantity) {
    if (_checkingOut) return;
    setState(() {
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

  void _editQuantity(Product product) {
    if (_checkingOut || _quantityOpen) return;
    final quantity = '${_cart[product.id] ?? 1}';
    _quantityController.value = TextEditingValue(
      text: quantity,
      selection: TextSelection(baseOffset: 0, extentOffset: quantity.length),
    );
    setState(() {
      _selectedId = product.id;
      _quantityOpen = true;
      _quantityError = null;
    });
  }

  void _saveEditedQuantity(Product product) {
    final quantity = int.tryParse(_quantityController.text);
    if (quantity == null) {
      _showQuantityError('Enter a quantity.');
      return;
    }
    if (quantity > product.totalStock) {
      _showQuantityError('Quantity exceeds available stock.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _quantityOpen = false;
      _quantityError = null;
    });
    _setQuantity(product, quantity);
  }

  void _showQuantityError(String message) {
    setState(() => _quantityError = message);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _quantityOpen) _quantityFocusNode.requestFocus();
    });
  }

  void _cancelEditedQuantity() {
    FocusScope.of(context).unfocus();
    setState(() {
      _quantityOpen = false;
      _quantityError = null;
    });
  }

  Future<void> _checkout(List<Product> products) async {
    if (_checkingOut || _quantityOpen) return;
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
        _paymentType = 'Cash';
        _selectedId = null;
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
        }
        return LayoutBuilder(
          builder: (context, constraints) {
            final windowClass = windowSizeClassForWidth(constraints.maxWidth);
            final wide = windowClass == WindowSizeClass.expanded;
            final catalog = _buildCatalog(context, data);
            final cart = _buildCart(context, productsById, compactPos: wide);
            if (!wide) {
              return DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    TabBar(
                      isScrollable: true,
                      tabs: [
                        const Tab(text: 'Products'),
                        Tab(
                          text:
                              'Current order (${_cart.values.fold<int>(0, (a, b) => a + b)})',
                        ),
                      ],
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: TabBarView(children: [catalog, cart]),
                      ),
                    ),
                  ],
                ),
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Padding(
                    key: const Key('pos-catalog-panel'),
                    padding: const EdgeInsets.all(8),
                    child: catalog,
                  ),
                ),
                Expanded(
                  child: Padding(
                    key: const Key('pos-order-panel'),
                    padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
                    child: cart,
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
    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.8);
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
                    maxCrossAxisExtent: 230,
                    mainAxisExtent:
                        (compact ? 126 : 146) * textScale +
                        (textScale - 1) * 50,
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
                          }),
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
              ],
            ),
            SizedBox(height: compact ? 4 : 8),
            Expanded(
              flex: 1,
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
                      key: const Key('pos-order-list'),
                      itemCount: entries.length,
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        final product = productsById[entry.key]!;
                        final editing =
                            _quantityOpen && _selectedId == product.id;
                        return _GroupedOrderItem(
                          product: product,
                          quantity: entry.value,
                          selected: _selectedId == product.id,
                          enabled: !_checkingOut && !_quantityOpen,
                          dense: compact,
                          editing: editing,
                          controller: _quantityController,
                          focusNode: _quantityFocusNode,
                          error: editing ? _quantityError : null,
                          onChanged: (_) {
                            if (_quantityError != null) {
                              setState(() => _quantityError = null);
                            }
                          },
                          onDone: () => _saveEditedQuantity(product),
                          onCancel: _cancelEditedQuantity,
                          onSelect: () => _editQuantity(product),
                          onDecrease: () =>
                              _setQuantity(product, entry.value - 1),
                          onIncrease: () =>
                              _setQuantity(product, entry.value + 1),
                        );
                      },
                    ),
            ),
            const Divider(),
            ...[
              _buildCartPaymentSummary(context, subtotal, compact),
              SizedBox(height: compact ? 4 : 8),
              SlideCheckout(
                key: const Key('checkout-button'),
                enabled: !_checkingOut && !_quantityOpen && entries.isNotEmpty,
                onConfirm: () => _checkout(productsById.values.toList()),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCartPaymentSummary(
    BuildContext context,
    double subtotal,
    bool compact,
  ) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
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
      Row(
        children: [
          for (final type in ['Cash', 'Pay', 'Bank'])
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: type == 'Bank' ? 0 : 4),
                child: Semantics(
                  selected: _paymentType == type,
                  child: _paymentType == type
                      ? FilledButton(
                          key: Key('payment-$type'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: _checkingOut
                              ? null
                              : () => setState(() => _paymentType = type),
                          child: Text(type),
                        )
                      : OutlinedButton(
                          key: Key('payment-$type'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            textStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: _checkingOut
                              ? null
                              : () => setState(() => _paymentType = type),
                          child: Text(type),
                        ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}

class _GroupedOrderItem extends StatelessWidget {
  const _GroupedOrderItem({
    required this.product,
    required this.quantity,
    required this.selected,
    required this.enabled,
    required this.dense,
    required this.editing,
    required this.controller,
    required this.focusNode,
    required this.error,
    required this.onChanged,
    required this.onDone,
    required this.onCancel,
    required this.onSelect,
    required this.onDecrease,
    required this.onIncrease,
  });

  final Product product;
  final int quantity;
  final bool selected;
  final bool enabled;
  final bool dense;
  final bool editing;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? error;
  final ValueChanged<String> onChanged;
  final VoidCallback onDone;
  final VoidCallback onCancel;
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          product.name,
                          maxLines: editing ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: dense ? 13 : 15,
                          ),
                        ),
                        Text(
                          '${formatNumber(product.salePrice)} × $quantity = ${formatCurrency(product.salePrice * quantity)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: dense ? 11 : 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!editing) ...[
                    _quantityControl(
                      context,
                      tooltip: 'Decrease quantity',
                      icon: Icons.remove,
                      onPressed: enabled ? onDecrease : null,
                      dense: dense,
                    ),
                    SizedBox(
                      width: 48,
                      child: TextButton(
                        key: Key('order-quantity-${product.id}'),
                        onPressed: enabled ? onSelect : null,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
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
                ],
              ),
              if (editing) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('sale-quantity-input'),
                        controller: controller,
                        focusNode: focusNode,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(9),
                        ],
                        onChanged: onChanged,
                        onSubmitted: (_) => onDone(),
                        decoration: const InputDecoration(
                          labelText: 'Quantity',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('cancel-sale-quantity'),
                      tooltip: 'Cancel quantity change',
                      onPressed: onCancel,
                      icon: const Icon(Icons.close_rounded),
                    ),
                    IconButton(
                      key: const Key('apply-quantity'),
                      tooltip: 'Set quantity',
                      onPressed: onDone,
                      icon: const Icon(Icons.check_rounded),
                    ),
                  ],
                ),
                if (error != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(error!, style: TextStyle(color: scheme.error)),
                  ),
              ],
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
    constraints: const BoxConstraints.tightFor(width: 48, height: 48),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    iconSize: 22,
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
