import 'package:material_ui/material_ui.dart';

import '../auth/local_auth_service.dart';
import '../data/backup_service.dart';
import '../data/pos_repository.dart';
import '../data/pos_service.dart';
import '../data/product_media.dart';
import '../navigation.dart';
import '../widgets/common_widgets.dart';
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
    super.key,
  });

  final BackupService? backups;
  final PosRepository repository;
  final LocalUser user;
  final VoidCallback onSignOut;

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
  int _revision = 0;

  List<PosSection> get _visibleSections => PosSection.values
      .where((section) => !section.adminOnly || _user.isAdmin)
      .toList(growable: false);

  void _select(PosSection section) {
    setState(() => _section = section);
  }

  void _onDataChanged() {
    setState(() => _revision++);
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
      if (current.name != _user.name) {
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
        key: const ValueKey('section-products'),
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
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 960 && size.height >= 760;
    final sections = _visibleSections;
    if (!sections.contains(_section) && !_section.adminOnly) {
      _section = PosSection.dashboard;
    }
    final scheme = Theme.of(context).colorScheme;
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
        title: Row(
          children: [
            if (wide) ...[
              Icon(Icons.point_of_sale_rounded, color: scheme.primary),
              const SizedBox(width: 10),
            ],
            Flexible(
              child: Text(
                _section.label,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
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
          Text(
            _user.name,
            style: const TextStyle(fontWeight: FontWeight.w600),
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
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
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
                    extended: size.width >= 1220,
                    selectedIndex: sections.indexOf(_section),
                    onDestinationSelected: (index) =>
                        _select(sections[index]),
                    labelType: size.width >= 1220
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    leading: const Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 8),
                      child: Icon(Icons.point_of_sale_rounded),
                    ),
                    destinations: [
                      for (final section in sections)
                        NavigationRailDestination(
                          icon: Icon(section.icon),
                          selectedIcon: Icon(section.selectedIcon),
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
