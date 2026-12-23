import 'package:material_ui/material_ui.dart';

import '../auth/local_auth_service.dart';
import '../data/backup_service.dart';
import '../data/pos_repository.dart';
import '../data/pos_service.dart';
import '../data/product_media.dart';
import '../navigation.dart';
import '../utils/layout.dart';
import '../widgets/common_widgets.dart';
import '../widgets/store_logo.dart';
import '../widgets/kiosk_header.dart';
import 'cashier_page.dart';
import 'dashboard_page.dart';
import 'expenses_page.dart';
import 'gallery_page.dart';
import 'products_page.dart';
import 'sales_page.dart';
import 'settings_page.dart';
import 'taxonomy_pages.dart';
import 'users_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.repository,
    required this.user,
    required this.onSignOut,
    this.backups,
    this.darkTheme = false,
    this.onDarkThemeChanged,
    super.key,
  });

  final BackupService? backups;
  final PosRepository repository;
  final LocalUser user;
  final VoidCallback onSignOut;
  final bool darkTheme;
  final ValueChanged<bool>? onDarkThemeChanged;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final LocalAuthService _authService = LocalAuthService(
    widget.repository,
  );
  late PosService _service = PosService(
    widget.repository,
    userId: widget.user.id,
    userName: widget.user.name,
  );
  late LocalUser _user = widget.user;
  PosSection _section = PosSection.dashboard;
  final List<({PosSection section, StockFilter filter})> _backHistory = [];
  int _revision = 0;
  StockFilter _filter = StockFilter.all;
  late Future<String> _message = _loadMessage();

  Future<String> _loadMessage() async => (await _service.setting()).marquee;

  List<PosSection> get _visibleSections => PosSection.values
      .where((section) => !section.adminOnly || _user.isAdmin)
      .toList(growable: false);

  void _select(PosSection section, {StockFilter filter = StockFilter.all}) {
    if (!mounted || !_visibleSections.contains(section)) return;
    final nextFilter = section == PosSection.products
        ? filter
        : StockFilter.all;
    if (_section == section && _filter == nextFilter) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _backHistory.add((section: _section, filter: _filter));
      _section = section;
      _filter = nextFilter;
    });
  }

  void _goBack() {
    if (_backHistory.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      final previous = _backHistory.removeLast();
      _section = previous.section;
      _filter = previous.filter;
    });
  }

  void _onDataChanged() {
    if (!mounted) return;
    setState(() {
      _revision++;
      if (_section == PosSection.settings) _message = _loadMessage();
    });
  }

  Future<void> _refreshSessionUser() async {
    try {
      final users = await _authService.listUsers();
      LocalUser? current;
      for (final user in users) {
        if (user.id == _user.id) {
          current = user;
          break;
        }
      }
      if (!mounted) return;
      if (current == null || !current.active) {
        widget.onSignOut();
        return;
      }
      if (current.name != _user.name ||
          current.role != _user.role ||
          current.email != _user.email) {
        setState(() {
          _user = current!;
          _service = PosService(
            widget.repository,
            userId: _user.id,
            userName: _user.name,
          );
          _revision++;
        });
      }
    } catch (_) {
      // Keep the current session if the user list cannot be refreshed.
    }
  }

  Widget _buildSection() {
    final section = _section;
    if (section.adminOnly && !_user.isAdmin) {
      return const EmptyHint(
        icon: Icons.lock_outline_rounded,
        title: 'Owner access required',
      );
    }
    return switch (section) {
      PosSection.dashboard => DashboardPage(
        key: const ValueKey('section-dashboard'),
        service: _service,
        user: _user,
        revision: _revision,
        onNavigate: _select,
      ),
      PosSection.cashier => CashierPage(
        key: const ValueKey('section-cashier'),
        service: _service,
        onDataChanged: _onDataChanged,
      ),
      PosSection.products => ProductsPage(
        key: ValueKey('section-products-${_filter.name}'),
        initialFilter: _filter,
        service: _service,
        onDataChanged: _onDataChanged,
      ),
      PosSection.gallery => GalleryPage(media: productMedia),
      PosSection.categories => CategoriesPage(
        key: const ValueKey('section-categories'),
        service: _service,
        onDataChanged: _onDataChanged,
      ),
      PosSection.brands => BrandsPage(
        key: const ValueKey('section-brands'),
        service: _service,
        onDataChanged: _onDataChanged,
      ),
      PosSection.suppliers => SuppliersPage(
        key: const ValueKey('section-suppliers'),
        service: _service,
        onDataChanged: _onDataChanged,
      ),
      PosSection.sales => SalesPage(
        key: const ValueKey('section-sales'),
        service: _service,
      ),
      PosSection.expenses => ExpensesPage(
        key: const ValueKey('section-expenses'),
        service: _service,
        onDataChanged: _onDataChanged,
      ),
      PosSection.users => UsersPage(
        key: const ValueKey('section-users'),
        authService: _authService,
        currentUser: _user,
        onUsersChanged: _refreshSessionUser,
      ),
      PosSection.settings => SettingsPage(
        key: const ValueKey('section-settings'),
        backups: widget.backups,
        onRestored: widget.onSignOut,
        service: _service,
        authService: _authService,
        currentUser: _user,
        onDataChanged: _onDataChanged,
        darkTheme: widget.darkTheme,
        onDarkThemeChanged: widget.onDarkThemeChanged,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) =>
          _buildForWidth(context, constraints.maxWidth),
    );
  }

  Widget _buildForWidth(BuildContext context, double availableWidth) {
    final compact = useCompactLayout(context);
    final windowClass = windowSizeClassForWidth(availableWidth);
    final wide = windowClass == WindowSizeClass.expanded;
    final narrow = windowClass == WindowSizeClass.compact;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final messageHeight = (26 * textScale).clamp(26.0, 48.0).toDouble();
    final sections = _visibleSections;
    _backHistory.removeWhere((entry) => !sections.contains(entry.section));
    if (!sections.contains(_section)) {
      _section = PosSection.dashboard;
      _filter = StockFilter.all;
    }
    final message = FutureBuilder<String>(
      future: _message,
      builder: (_, snapshot) {
        final text = snapshot.data ?? '';
        return text.isEmpty
            ? const SizedBox.shrink()
            : HeaderMessage(text, key: ValueKey(text));
      },
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: wide
            ? null
            : Builder(
                builder: (context) => IconButton(
                  tooltip: 'Open navigation',
                  onPressed: () => Scaffold.of(context).openDrawer(),
                  icon: const Icon(Icons.menu_rounded),
                ),
              ),
        titleSpacing: 8,
        title: Row(
          children: [
            IconButton(
              key: const Key('navigation-back'),
              tooltip: _backHistory.isEmpty
                  ? 'Back'
                  : 'Back to ${_backHistory.last.section.label}',
              onPressed: _backHistory.isEmpty ? null : _goBack,
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            if (availableWidth >= 450) ...[
              const StoreLogo(width: 52),
              const SizedBox(width: 10),
            ],
            if (narrow)
              Expanded(
                child: Text(_section.label, overflow: TextOverflow.ellipsis),
              )
            else
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: availableWidth * .24),
                child: Text(_section.label, overflow: TextOverflow.ellipsis),
              ),
            if (!narrow) ...[
              const SizedBox(width: 16),
              Expanded(child: message),
            ],
          ],
        ),
        bottom: !wide
            ? PreferredSize(
                preferredSize: Size.fromHeight(messageHeight),
                child: SizedBox(
                  height: messageHeight,
                  width: double.infinity,
                  child: message,
                ),
              )
            : null,
        actions: [
          if (wide)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: InfoPill(
                label: _user.isAdmin ? 'Owner' : 'Staff',
                icon: _user.isAdmin
                    ? Icons.shield_outlined
                    : Icons.person_outline_rounded,
              ),
            ),
          const SizedBox(width: 10),
          if (!narrow && !compact) ...[
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: availableWidth * 0.14),
              child: Text(
                _user.name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 16),
          ],
          if (!narrow) KioskClock(compact: compact || textScale >= 1.4),
          if (windowClass == WindowSizeClass.medium)
            IconButton(
              tooltip: 'Settings',
              onPressed: () => _select(PosSection.settings),
              icon: const Icon(Icons.settings_outlined),
            ),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Sign out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        18,
                        compact ? 6 : 8,
                        18,
                        compact ? 10 : 14,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Andromeda POS',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${_user.name} · '
                            '${_user.isAdmin ? 'Owner' : 'Staff'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final section in sections)
                            ListTile(
                              key: Key('nav-${section.name}'),
                              selected: section == _section,
                              leading: Icon(
                                section == _section
                                    ? section.selectedIcon
                                    : section.icon,
                              ),
                              title: Text(section.label),
                              onTap: () {
                                Navigator.of(context).pop();
                                _select(section);
                              },
                            ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout_rounded),
                      title: const Text('Sign out'),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onSignOut();
                      },
                    ),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  NavigationRail(
                    scrollable: true,
                    extended: availableWidth >= 1360,
                    selectedIndex: sections.indexOf(_section),
                    onDestinationSelected: (index) => _select(sections[index]),
                    labelType: compact || availableWidth >= 1360
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,

                    destinations: [
                      for (final section in sections)
                        NavigationRailDestination(
                          icon: Icon(
                            section.icon,
                            key: Key('rail-nav-${section.name}'),
                          ),
                          selectedIcon: Icon(
                            section.selectedIcon,
                            key: Key('rail-nav-${section.name}'),
                          ),
                          label: Text(section.label),
                        ),
                    ],
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(child: _buildSection()),
                ],
              )
            : _buildSection(),
      ),
    );
  }
}
