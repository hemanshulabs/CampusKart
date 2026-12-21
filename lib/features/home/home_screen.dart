import 'package:flutter/material.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/catalog/catalog_category_icon.dart';
import '../../core/config/app_theme.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/notifications/push_notifications.dart';
import '../../core/widgets/kart_ui.dart';
import '../catalog/data/staff_catalog_repository.dart';
import '../catalog/discovery_screen.dart';
import '../catalog/product_category_listing_screen.dart';
import '../catalog/product_details_screen.dart';
import '../catalog/product_search_results_screen.dart';
import '../catalog/widgets/product_image.dart';
import '../orders/help_support_screen.dart';
import '../orders/order_history_screen.dart';
import '../cart/shopping_cart_screen.dart';
import '../auth/sign_in_screen.dart';
import 'staff_profile_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.catalogRepository, this.sessionToken});

  final StaffCatalogRepository? catalogRepository;
  final Future<String> Function()? sessionToken;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final int _currentIndex = 0;
  late final StaffCatalogRepository _catalogRepository;
  List<CatalogCategory> _categories = const [];
  List<CampusProduct> _products = const [];
  bool _catalogLoading = true;
  String? _catalogError;
  int _requestSequence = 0;

  @override
  void initState() {
    super.initState();
    _catalogRepository = widget.catalogRepository ?? StaffCatalogRepository();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadCatalog();
      if (ModalRoute.of(context)?.isCurrent == true) {
        PushNotifications.instance.onStaffHomeVisible();
      }
    });
  }

  Future<void> _loadCatalog() async {
    final request = ++_requestSequence;
    try {
      final sessionToken = widget.sessionToken;
      final auth = sessionToken == null ? clerkAuthOrNull(context) : null;
      if (sessionToken == null && auth == null) {
        throw StateError(
          'Sign-in is unavailable right now. Please reopen the app.',
        );
      }
      final token = sessionToken != null
          ? await sessionToken()
          : (await auth!.sessionToken()).jwt;
      final categories = await _catalogRepository.categories(token);
      final products = await _catalogRepository.products(token);
      if (!mounted || request != _requestSequence) return;
      setState(() {
        _categories = categories;
        _products = products;
        _catalogLoading = false;
        _catalogError = null;
      });
    } catch (error) {
      if (!mounted || request != _requestSequence) return;
      final message = error is CampusApiException && error.statusCode == 401
          ? 'Your session has expired. Sign in again to browse the catalog.'
          : error is CampusApiException
          ? 'Catalog is temporarily unavailable. Retry when the service is ready.'
          : 'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.';
      setState(() {
        _catalogLoading = false;
        _catalogError = message;
      });
      debugPrint('CampusKart catalog load failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.canvas,
      drawer: _buildDrawer(),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadCatalog,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              _buildAppBar(),
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Material(
                              color: KartColors.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: const BorderSide(color: KartColors.line),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _search,
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 15,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.search_rounded,
                                        size: 22,
                                        color: KartColors.inkSoft,
                                      ),
                                      SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Search campus products',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: KartColors.muted,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton.filled(
                            tooltip: 'Browse catalog filters',
                            onPressed: _browse,
                            style: IconButton.styleFrom(
                              minimumSize: const Size.square(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.tune_rounded, size: 22),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildMainCategories(),
                    const SizedBox(height: 12),
                    _buildSectionHeader('Products'),
                    const SizedBox(height: 6),
                  ],
                ),
              ),
              _buildProductSliver(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildDrawer() => KartDrawer(
    workspaceLabel: 'Staff workspace',
    sections: [
      KartDrawerSection(
        heading: 'Browse',
        items: [
          KartDrawerItem(
            icon: Icons.storefront_rounded,
            label: 'Shop',
            selected: true,
            onTap: () => Navigator.pop(context),
          ),
          KartDrawerItem(
            icon: Icons.grid_view_rounded,
            label: 'Full catalog',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DiscoveryScreen(
                    repository: _catalogRepository,
                    sessionToken: widget.sessionToken,
                  ),
                ),
              );
            },
          ),
          KartDrawerItem(
            icon: Icons.shopping_cart_outlined,
            label: 'Your basket',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ShoppingCartScreen()),
              );
            },
          ),
        ],
      ),
      KartDrawerSection(
        heading: 'Orders & updates',
        items: [
          KartDrawerItem(
            icon: Icons.receipt_long_rounded,
            label: 'Orders',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const OrderHistoryScreen()),
              );
            },
          ),
          KartDrawerItem(
            icon: Icons.notifications_none_rounded,
            label: 'Notifications',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
          ),
          KartDrawerItem(
            icon: Icons.help_outline_rounded,
            label: 'Help & Support',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HelpSupportScreen()),
              );
            },
          ),
        ],
      ),
      KartDrawerSection(
        heading: 'Account',
        items: [
          KartDrawerItem(
            icon: Icons.person_outline_rounded,
            label: 'My Profile',
            onTap: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StaffProfileScreen()),
              );
            },
          ),
        ],
      ),
    ],
  );

  Widget _buildProductSliver() {
    if (_catalogLoading) {
      return const SliverToBoxAdapter(
        child: SizedBox(
          height: 180,
          child: Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Loading catalog products',
            ),
          ),
        ),
      );
    }

    if (_catalogError != null) {
      final isExpired = _catalogError!.contains('session has expired');
      return SliverToBoxAdapter(
        child: Container(
          height: 220,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isExpired ? Icons.lock_clock_outlined : Icons.cloud_off_rounded,
                size: 40,
                color: KartColors.muted,
              ),
              const SizedBox(height: 12),
              Text(
                _catalogError!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: KartColors.muted, height: 1.4),
              ),
              const SizedBox(height: 16),
              FilledButton.tonalIcon(
                onPressed: isExpired
                    ? () async {
                        await ClerkAuth.of(context, listen: false).signOut();
                        if (!mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const SignInScreen(),
                          ),
                          (route) => false,
                        );
                      }
                    : _loadCatalog,
                icon: Icon(
                  isExpired ? Icons.login_rounded : Icons.refresh_rounded,
                ),
                label: Text(isExpired ? 'Sign in' : 'Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_products.isEmpty) {
      return const SliverToBoxAdapter(
        child: KartCard(
          margin: EdgeInsets.fromLTRB(16, 0, 16, 28),
          padding: EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(Icons.inventory_2_outlined, color: KartColors.muted),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'No published products are available yet. Check back after the catalog team publishes items.',
                  style: TextStyle(
                    color: KartColors.muted,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      sliver: SliverGrid.builder(
        gridDelegate: productGridLayout(context),
        itemCount: _products.length,
        itemBuilder: (context, index) {
          final product = _products[index];
          return StaffProductGridCard(
            product: product,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductDetailsScreen(
                  productId: product.id,
                  repository: _catalogRepository,
                  sessionToken: widget.sessionToken,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _browse() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => DiscoveryScreen(
        repository: _catalogRepository,
        sessionToken: widget.sessionToken,
      ),
    ),
  );

  void _search() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ProductSearchResultsScreen(
        query: '',
        repository: _catalogRepository,
        sessionToken: widget.sessionToken,
      ),
    ),
  );

  Widget _buildAppBar() => SliverAppBar(
    pinned: true,
    automaticallyImplyLeading: false,
    toolbarHeight: 72,
    backgroundColor: KartColors.canvas,
    surfaceTintColor: Colors.transparent,
    leadingWidth: 68,
    titleSpacing: 0,
    leading: Builder(
      builder: (ctx) => Center(
        child: KartIconCircleButton(
          icon: Icons.menu_rounded,
          tooltip: 'Open menu',
          size: 48,
          background: Colors.transparent,
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        ),
      ),
    ),
    title: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'K. K. Wagh Campus',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        Row(
          children: [
            Icon(
              Icons.location_on_outlined,
              size: 14,
              color: KartColors.primary,
            ),
            SizedBox(width: 3),
            Flexible(
              child: Text(
                'Campus pickup',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: KartColors.muted,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
    actions: [
      KartIconCircleButton(
        icon: Icons.notifications_none_rounded,
        tooltip: 'Notifications',
        background: Colors.transparent,
        size: 48,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NotificationsScreen()),
        ),
      ),
      const SizedBox(width: 12),
    ],
  );

  Widget _buildMainCategories() {
    if (_catalogLoading) {
      return const SizedBox(
        height: 84,
        child: Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'Loading catalog categories',
          ),
        ),
      );
    }
    if (_catalogError != null) return const SizedBox.shrink();
    if (_categories.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text('No categories are available yet.'),
      );
    }
    return SizedBox(
      height: 30 + MediaQuery.textScalerOf(context).scale(18),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Material(
              color: KartColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: const BorderSide(color: KartColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProductCategoryListingScreen(
                      categoryName: category.name,
                      repository: _catalogRepository,
                      sessionToken: widget.sessionToken,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      catalogCategoryIconView(
                        category.name,
                        size: 18,
                        color: KartColors.primaryDark,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        category.name,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: KartColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: KartSectionHeader(
        title: title,
        actionLabel: 'See all',
        onAction: _browse,
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: KartColors.surface,
        border: Border(top: BorderSide(color: KartColors.line, width: 0.75)),
      ),
      child: NavigationBar(
        selectedIndex: _currentIndex,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        onDestinationSelected: (index) {
          if (index == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const OrderHistoryScreen(),
              ),
            );
          } else if (index == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ShoppingCartScreen(),
              ),
            );
          } else if (index == 3) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const StaffProfileScreen(),
              ),
            );
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined, color: KartColors.muted),
            selectedIcon: Icon(
              Icons.storefront_rounded,
              color: KartColors.primary,
            ),
            label: 'Shop',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined, color: KartColors.muted),
            selectedIcon: Icon(
              Icons.receipt_long_rounded,
              color: KartColors.primary,
            ),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined, color: KartColors.muted),
            selectedIcon: Icon(
              Icons.shopping_cart_rounded,
              color: KartColors.primary,
            ),
            label: 'Cart',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded, color: KartColors.muted),
            selectedIcon: Icon(Icons.person_rounded, color: KartColors.primary),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
