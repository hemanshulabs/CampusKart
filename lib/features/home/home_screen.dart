import 'package:flutter/material.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_category.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/catalog/catalog_category_icon.dart';
import '../../core/config/app_theme.dart';
import '../../core/auth/clerk_context.dart';
import '../../core/notifications/push_notifications.dart';
import '../catalog/data/staff_catalog_repository.dart';
import '../catalog/discovery_screen.dart';
import '../catalog/product_category_listing_screen.dart';
import '../catalog/product_search_results_screen.dart';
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
          'Clerk authentication is unavailable in this preview.',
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
      backgroundColor: KartColors.surface,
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
                    const SizedBox(height: 12),
                    _buildSearchBar(),
                    const SizedBox(height: 24),
                    _buildMainCategories(),
                    const Divider(
                      height: 32,
                      thickness: 8,
                      color: KartColors.canvas,
                    ),
                    _buildSectionHeader('Available campus products'),
                    const SizedBox(height: 16),
                    _buildProductList(),
                    const SizedBox(height: 32),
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
          return SizedBox(
            width: 180,
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: KartColors.canvas,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: product.imageUrl == null
                            ? const Icon(
                                Icons.shopping_basket_outlined,
                                size: 44,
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
                    const SizedBox(height: 8),
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${product.formattedPrice} / ${product.unit}',
                      style: const TextStyle(
                        color: KartColors.muted,
                        fontSize: 12,
                      ),
                    ),
                    Semantics(
                      label: product.stockQuantity > 0
                          ? 'Stock status: In stock'
                          : 'Stock status: Out of stock',
                      child: Text(
                        product.stockQuantity > 0 ? 'In stock' : 'Out of stock',
                        style: TextStyle(
                          color: product.stockQuantity > 0
                              ? Colors.green.shade700
                              : KartColors.primary,
                          fontSize: 12,
                        ),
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

  Widget _buildAppBar() {
    return SliverAppBar(
      automaticallyImplyLeading: false,
      backgroundColor: KartColors.surface,
      elevation: 0,
      pinned: true,
      title: Semantics(
        label: 'Pickup location: K. K. Wagh Campus',
        child: const Row(
          children: [
            Icon(Icons.location_on, color: KartColors.ink, size: 20),
            SizedBox(width: 8),
            Text(
              'K. K. Wagh Campus',
              style: TextStyle(
                color: KartColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(width: 4),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              color: KartColors.ink,
              size: 20,
            ),
          ],
        ),
      ),
      actions: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(
            Icons.notifications_none_rounded,
            color: KartColors.ink,
          ),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const NotificationsScreen(),
              ),
            );
          },
        ),
        IconButton(
          tooltip: 'Shopping Cart',
          icon: const Icon(Icons.shopping_cart_outlined, color: KartColors.ink),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ShoppingCartScreen(),
              ),
            );
          },
        ),
        const SizedBox(width: 8),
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
              borderRadius: BorderRadius.circular(12),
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
                height: 44,
                decoration: BoxDecoration(
                  color: KartColors.canvas,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  children: [
                    SizedBox(width: 12),
                    Icon(Icons.search_rounded, color: KartColors.ink, size: 20),
                    SizedBox(width: 12),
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
          const SizedBox(width: 12),
          SizedBox(
            height: 44,
            width: 44,
            child: IconButton.filledTonal(
              tooltip: 'Browse catalog filters',
              padding: EdgeInsets.zero,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => DiscoveryScreen(
                    repository: _catalogRepository,
                    sessionToken: widget.sessionToken,
                  ),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainCategories() {
    if (_catalogLoading) {
      return const SizedBox(
        height: 80,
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
          return InkWell(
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
              width: 96,
              child: Column(
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(
                      color: KartColors.canvas,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: catalogCategoryIconView(category.name),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: KartColors.ink,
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

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          Container(
            height: 28,
            width: 28,
            decoration: const BoxDecoration(
              color: KartColors.canvas,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: KartColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: KartColors.line, width: 0.5)),
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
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
        type: BottomNavigationBarType.fixed,
        backgroundColor: KartColors.surface,
        selectedItemColor: KartColors.primary,
        unselectedItemColor: KartColors.muted,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontFamily: 'CampusSans',
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontFamily: 'CampusSans',
        ),
        items: const [
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Icon(Icons.storefront_rounded),
            ),
            label: 'Shop',
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Icon(Icons.receipt_long_rounded),
            ),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Icon(Icons.shopping_cart_outlined),
            ),
            label: 'Cart',
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 4),
              child: Icon(Icons.person_outline_rounded),
            ),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
