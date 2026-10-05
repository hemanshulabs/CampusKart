import 'package:flutter/material.dart';
import 'package:clerk_flutter/clerk_flutter.dart';
import '../../core/auth/campus_api_client.dart';
import '../../core/catalog/catalog_product.dart';
import '../../core/config/app_theme.dart';
import '../catalog/discovery_screen.dart';
import '../orders/order_history_screen.dart';
import '../cart/shopping_cart_screen.dart';
import 'staff_profile_screen.dart';
import 'notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final int _currentIndex = 0;
  final CampusApiClient _apiClient = CampusApiClient();
  List<CampusProduct> _products = const [];
  bool _catalogLoading = true;
  String? _catalogError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCatalog());
  }

  Future<void> _loadCatalog() async {
    try {
      final auth = ClerkAuth.of(context, listen: false);
      final token = await auth.sessionToken();
      final products = await _apiClient.getProducts(token.jwt);
      if (!mounted) return;
      setState(() {
        _products = products;
        _catalogLoading = false;
        _catalogError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _catalogLoading = false;
        _catalogError = 'Catalog unavailable. Pull to retry when connected.';
      });
      debugPrint('CampusKart catalog load failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KartColors.surface,
      body: SafeArea(
        child: CustomScrollView(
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
                  _buildCuisineCategories(),
                  const SizedBox(height: 16),
                  _buildActionChips(),
                  const SizedBox(height: 24),
                  _buildPromoBanner(),
                  const SizedBox(height: 32),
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
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildProductList() {
    if (_catalogLoading) {
      return const SizedBox(
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_catalogError != null) {
      return SizedBox(
        height: 180,
        child: Center(
          child: FilledButton.tonalIcon(
            onPressed: _loadCatalog,
            icon: const Icon(Icons.refresh),
            label: Text(_catalogError!),
          ),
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
                              )
                            : Image.network(
                                product.imageUrl!,
                                fit: BoxFit.cover,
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
                    Text(
                      product.stockQuantity > 0 ? 'In stock' : 'Out of stock',
                      style: TextStyle(
                        color: product.stockQuantity > 0
                            ? Colors.green.shade700
                            : KartColors.primary,
                        fontSize: 12,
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
      backgroundColor: KartColors.surface,
      elevation: 0,
      pinned: true,
      title: Row(
        children: [
          const Icon(Icons.location_on, color: KartColors.ink, size: 20),
          const SizedBox(width: 8),
          const Text(
            'K. K. Wagh Campus',
            style: TextStyle(
              color: KartColors.ink,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: KartColors.ink,
            size: 20,
          ),
        ],
      ),
      actions: [
        IconButton(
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
            child: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DiscoveryScreen()),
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
                    Text(
                      'Search campus products',
                      style: TextStyle(
                        color: KartColors.muted,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: KartColors.canvas,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.tune_rounded,
              color: KartColors.ink,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainCategories() {
    final categories = [
      {
        'icon': Icons.local_offer_rounded,
        'name': 'Deals',
        'color': KartColors.primary,
      },
      {
        'icon': Icons.storefront_rounded,
        'name': 'Canteens',
        'color': const Color(0xFFF0B94D),
      },
      {
        'icon': Icons.coffee_rounded,
        'name': 'Cafes',
        'color': const Color(0xFF17634A),
      },
      {
        'icon': Icons.shopping_bag_rounded,
        'name': 'Stationery',
        'color': const Color(0xFFD9664C),
      },
      {
        'icon': Icons.local_printshop_rounded,
        'name': 'Print',
        'color': const Color(0xFF4A90E2),
      },
    ];

    return SizedBox(
      height: 80,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final cat = categories[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                Container(
                  height: 52,
                  width: 52,
                  decoration: BoxDecoration(
                    color: (cat['color'] as Color).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    cat['icon'] as IconData,
                    color: cat['color'] as Color,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  cat['name'] as String,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: KartColors.ink,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildCuisineCategories() {
    final cuisines = [
      {
        'icon': Icons.tapas_rounded,
        'name': 'Snacks',
        'color': const Color(0xFFF0B94D),
      },
      {
        'icon': Icons.local_cafe_rounded,
        'name': 'Beverages',
        'color': const Color(0xFF17634A),
      },
      {
        'icon': Icons.lunch_dining_rounded,
        'name': 'Meals',
        'color': const Color(0xFFD9664C),
      },
      {
        'icon': Icons.fastfood_rounded,
        'name': 'Fast Food',
        'color': const Color(0xFF4A90E2),
      },
      {
        'icon': Icons.cake_rounded,
        'name': 'Desserts',
        'color': const Color(0xFF9B51E0),
      },
    ];

    return SizedBox(
      height: 100,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: cuisines.length,
        itemBuilder: (context, index) {
          final cat = cuisines[index];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: (cat['color'] as Color).withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Icon(
                      cat['icon'] as IconData,
                      size: 32,
                      color: cat['color'] as Color,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  cat['name'] as String,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: KartColors.ink,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionChips() {
    final chips = [
      {'icon': Icons.delivery_dining_rounded, 'label': 'Delivery'},
      {'icon': Icons.directions_walk_rounded, 'label': 'Pickup'},
      {'icon': Icons.local_offer_rounded, 'label': 'Offers'},
      {'icon': Icons.star_rounded, 'label': 'Top Rated'},
    ];

    return SizedBox(
      height: 32,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        itemBuilder: (context, index) {
          final chip = chips[index];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: KartColors.surface,
                border: Border.all(color: KartColors.line),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    chip['icon'] as IconData,
                    size: 14,
                    color: KartColors.ink,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    chip['label'] as String,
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

  Widget _buildPromoBanner() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: const Color(0xFFE8F3EF), // Light mint green
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Free Delivery',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: KartColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'On your first campus order',
                      style: TextStyle(
                        fontSize: 12,
                        color: KartColors.ink,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF17634A),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Learn more',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              width: 120,
              decoration: const BoxDecoration(
                color: Color(0xFFD1E8E0),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.fastfood_rounded,
                  size: 48,
                  color: Color(0xFF17634A),
                ),
              ),
            ),
          ],
        ),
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

  // Retained as a visual reference until the legacy preview section is removed.
  // ignore: unused_element
  Widget _buildRestaurantList(BuildContext context) {
    final restaurants = [
      {
        'name': 'Main Canteen',
        'time': '10-15 min',
        'rating': '4.8',
        'fee': 'Free delivery',
        'color': const Color(0xFFE5D5C5),
      },
      {
        'name': 'Nescafe',
        'time': '5-10 min',
        'rating': '4.9',
        'fee': 'Free delivery',
        'color': const Color(0xFFC5D5E5),
      },
    ];

    return SizedBox(
      height: 180,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemCount: restaurants.length,
        itemBuilder: (context, index) {
          final res = restaurants[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const DiscoveryScreen(),
                ),
              );
            },
            child: Container(
              width: 240,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 120,
                    decoration: BoxDecoration(
                      color: res['color'] as Color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.storefront_rounded,
                        size: 40,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        res['name'] as String,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: KartColors.canvas,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            const Text(
                              'Ã¢Ëœâ€¦',
                              style: TextStyle(
                                fontSize: 10,
                                color: KartColors.ink,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              res['rating'] as String,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        'Ã¢â€šÂ¹0 delivery fee',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: KartColors.muted,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Ã¢â‚¬Â¢',
                        style: TextStyle(color: KartColors.muted, fontSize: 10),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        res['time'] as String,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: KartColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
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
