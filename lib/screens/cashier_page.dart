import 'package:material_ui/material_ui.dart';

import '../data/pos_service.dart';
import '../models/pos_models.dart';
import '../utils/formatters.dart';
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
  const _CashierData({
    required this.products,
    required this.categories,
    required this.setting,
  });

  final List<Product> products;
  final List<ProductCategory> categories;
  final AppSetting setting;
}

class _CashierPageState extends State<CashierPage> {
  Future<_CashierData>? _future;
  final Map<String, int> _cart = <String, int>{};
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  String? _categoryId;
  String _paymentType = 'Cash';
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
    final setting = await widget.service.setting();
    return _CashierData(
      products: products,
      categories: categories,
      setting: setting,
    );
  }

  void _addToCart(Product product) {
    if (product.totalStock <= 0) {
      showPosSnack(
        context,
        '${product.name} is out of stock.',
        error: true,
      );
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
    });
  }

  void _setQuantity(Product product, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _cart.remove(product.id);
      } else if (quantity > product.totalStock) {
        _cart[product.id] = product.totalStock;
      } else {
        _cart[product.id] = quantity;
      }
    });
  }

  Future<void> _checkout(List<Product> products) async {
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
              (entry) => CartLine(
                productId: entry.key,
                quantity: entry.value,
              ),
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
        setState(() => _future = _load());
      }
    } catch (error) {
      if (mounted) {
        showPosSnack(
          context,
          'Checkout failed: $error',
          error: true,
        );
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
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final catalog = _buildCatalog(context, data, compact: !wide);
            final cart = _buildCart(
              context,
              productsById,
              data.setting,
              compact: !wide,
            );
            if (!wide) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    catalog,
                    const SizedBox(height: 18),
                    cart,
                  ],
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: catalog),
                  const SizedBox(width: 18),
                  SizedBox(
                    width: constraints.maxWidth >= 1120 ? 380 : 330,
                    child: cart,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCatalog(
    BuildContext context,
    _CashierData data, {
    required bool compact,
  }) {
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
          title: 'Point of Sale',
          subtitle:
              '${data.products.length} products · '
              '${data.products.where((p) => p.totalStock > 0).length} available',
        ),
        const SizedBox(height: 14),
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
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _categoryId == null,
                    onSelected: (_) => setState(() => _categoryId = null),
                  ),
                ),
                for (final category in data.categories)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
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
        const SizedBox(height: 14),
        _maybeExpand(
          compact: compact,
          child: filtered.isEmpty
              ? const EmptyHint(
                  icon: Icons.inventory_2_outlined,
                  title: 'No products found',
                  message:
                      'Add products from the Products section or adjust your filter.',
                )
              : GridView.builder(
                  key: const Key('cashier-product-grid'),
                  shrinkWrap: compact,
                  physics: compact
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: filtered.length,
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 230,
                        mainAxisExtent: 146,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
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
    Map<String, Product> productsById,
    AppSetting setting, {
    required bool compact,
  }) {
    final entries = _cart.entries
        .where((entry) => productsById.containsKey(entry.key))
        .toList();
    double subtotal = 0;
    var itemCount = 0;
    for (final entry in entries) {
      final product = productsById[entry.key]!;
      subtotal += product.salePrice * entry.value;
      itemCount += entry.value;
    }

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Current order',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                InfoPill(label: '$itemCount items'),
                if (entries.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear cart',
                    onPressed: () => setState(_cart.clear),
                    icon: const Icon(Icons.delete_sweep_outlined),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (entries.isEmpty)
              _maybeExpand(
                compact: compact,
                child: const EmptyHint(
                  icon: Icons.shopping_cart_outlined,
                  title: 'Cart is empty',
                  message: 'Tap a product to add it to this sale.',
                ),
              )
            else
              _maybeExpand(
                compact: compact,
                child: ListView.separated(
                  shrinkWrap: compact,
                  physics: compact
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  itemCount: entries.length,
                  separatorBuilder: (context, index) =>
                      const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final product = productsById[entry.key]!;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${formatNumber(product.salePrice)} × '
                                  '${entry.value} = '
                                  '${formatCurrency(product.salePrice * entry.value)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Decrease quantity',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _setQuantity(product, entry.value - 1),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              SizedBox(
                                width: 26,
                                child: Text(
                                  '${entry.value}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Increase quantity',
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _setQuantity(product, entry.value + 1),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Subtotal',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                Text(
                  formatCurrency(subtotal),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'Cash',
                  icon: Icon(Icons.payments_outlined, size: 18),
                  label: Text('Cash'),
                ),
                ButtonSegment(
                  value: 'Card',
                  icon: Icon(Icons.credit_card_rounded, size: 18),
                  label: Text('Card'),
                ),
                ButtonSegment(
                  value: 'Mobile',
                  icon: Icon(Icons.phone_android_rounded, size: 18),
                  label: Text('Mobile'),
                ),
              ],
              selected: {_paymentType},
              onSelectionChanged: (selection) =>
                  setState(() => _paymentType = selection.first),
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
                textStyle: WidgetStatePropertyAll(
                  TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('checkout-button'),
              onPressed: _checkingOut || entries.isEmpty
                  ? null
                  : () => _checkout(productsById.values.toList()),
              icon: _checkingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_circle_outline_rounded),
              label: Text(
                _checkingOut
                    ? 'Processing…'
                    : 'Checkout · ${formatCurrency(subtotal)}',
              ),
            ),
            if (setting.marquee.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                setting.marquee,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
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
    final scheme = Theme.of(context).colorScheme;
    final disabled = product.totalStock <= 0;
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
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

Widget _maybeExpand({required bool compact, required Widget child}) =>
    compact ? child : Expanded(child: child);
