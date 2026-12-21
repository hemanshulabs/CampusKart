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
                    Container(
                      color: KartColors.surface,
                      padding: const EdgeInsets.only(top: 10, bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSearchBar(),
                          const SizedBox(height: 18),
                          _buildMainCategories(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _buildSectionHeader('Available campus products'),
                    const SizedBox(height: 12),
                    _buildProductList(),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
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

  Widget _buildProductList() {
    if (_catalogLoading) {
      return const SizedBox(
        height: 180,
        child: Center(
          child: CircularProgressIndicator(
            semanticsLabel: 'Loading catalog products',
          ),
        ),
      );
    }

    if (_catalogError != null) {
      final isExpired = _catalogError!.contains('session has expired');
      return Container(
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
                        MaterialPageRoute(builder: (_) => const SignInScreen()),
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
      );
    }

    if (_products.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: KartColors.canvas,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          children: [
            Icon(Icons.inventory_2_outlined, color: KartColors.muted),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'No published products are available yet. Check back after the catalog team publishes items.',
                style: TextStyle(color: KartColors.muted, height: 1.4),
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 220,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _products.length,
        separatorBuilder: (context, index) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final product = _products[index];
          final inStock = product.stockQuantity > 0;
          return SizedBox(
            width: 176,
            child: KartCard(
              padding: const EdgeInsets.all(10),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: KartColors.subtle,
                        borderRadius: BorderRadius.circular(KartRadii.md),
                      ),
                      child: product.imageUrl == null
                          ? const Icon(
                              Icons.shopping_basket_outlined,
                              size: 40,
                              color: KartColors.muted,
                              semanticLabel: 'No product image',
                            )
                          : Image.network(
                              product.imageUrl!,
                              fit: BoxFit.cover,
                              semanticLabel:
                                  'Product image for ${product.name}',
                              errorBuilder: (context, error, stackTrace) =>
                                  const Center(
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      semanticLabel:
                                          'Failed to load product image',
                                    ),
                                  ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${product.formattedPrice} / ${product.unit}',
                    style: const TextStyle(
                      color: KartColors.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Semantics(
                    label: inStock
                        ? 'Stock status: In stock'
                        : 'Stock status: Out of stock',
                    child: Text(
                      inStock ? 'In stock' : 'Out of stock',
                      style: TextStyle(
                        color: inStock ? KartColors.success : KartColors.danger,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAppBar() {
    return SliverAppBar(
      automaticallyImplyLeading: false,
      backgroundColor: KartColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      pinned: true,
      leadingWidth: 56,
      leading: Center(
        child: Builder(
          builder: (scaffoldContext) => KartIconCircleButton(
            tooltip: 'Open menu',
            icon: Icons.menu_rounded,
            size: 38,
            onPressed: () => Scaffold.of(scaffoldContext).openDrawer(),
          ),
        ),
      ),
      titleSpacing: 6,
      title: Semantics(
        label: 'Pickup location: K. K. Wagh Campus',
        child: const Row(
          children: [
            Icon(Icons.location_on, color: KartColors.primary, size: 18),
            SizedBox(width: 5),
            Flexible(
              child: Text(
                'K. K. Wagh Campus',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: KartColors.ink,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.25,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        KartIconCircleButton(
          tooltip: 'Notifications',
          icon: Icons.notifications_none_rounded,
          size: 38,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NotificationsScreen(),
              ),
            );
          },
        ),
        const SizedBox(width: 8),
        KartIconCircleButton(
          tooltip: 'Shopping Cart',
          icon: Icons.shopping_cart_outlined,
          size: 38,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ShoppingCartScreen(),
              ),
            );
          },
        ),
        const SizedBox(width: 12),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(KartRadii.pill),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProductSearchResultsScreen(
                    query: '',
                    repository: _catalogRepository,
                    sessionToken: widget.sessionToken,
                  ),
                ),
              ),
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: KartColors.subtle,
                  borderRadius: BorderRadius.circular(KartRadii.pill),
                ),
                child: const Row(
                  children: [
                    SizedBox(width: 16),
                    Icon(Icons.search_rounded, color: KartColors.ink, size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search campus products',
                        style: TextStyle(
                          color: KartColors.muted,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          KartIconCircleButton(
            tooltip: 'Browse catalog filters',
            icon: Icons.tune_rounded,
            size: 46,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DiscoveryScreen(
                  repository: _catalogRepository,
                  sessionToken: widget.sessionToken,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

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
      height: 92,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final tint = kartCategoryTint(category.name);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(KartRadii.md),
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
              child: SizedBox(
                width: 80,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      height: 54,
                      width: 54,
                      decoration: BoxDecoration(
                        color: tint.background,
                        borderRadius: BorderRadius.circular(KartRadii.lg),
                      ),
                      child: catalogCategoryIconView(
                        category.name,
                        size: 24,
                        color: tint.foreground,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: KartColors.ink,
                      ),
                    ),
                  ],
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
        onAction: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DiscoveryScreen(
              repository: _catalogRepository,
              sessionToken: widget.sessionToken,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        color: KartColors.surface,
        border: Border(top: BorderSide(color: KartColors.line, width: 0.8)),
      ),
      child: NavigationBar(
        selectedIndex: _currentIndex,
        backgroundColor: KartColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: KartColors.primarySoft,
        height: 66,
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
