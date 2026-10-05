import 'package:flutter/material.dart';
import '../../core/config/app_theme.dart';

class ProductSearchResultsScreen extends StatefulWidget {
  final String query;
  const ProductSearchResultsScreen({super.key, required this.query});

  @override
  State<ProductSearchResultsScreen> createState() =>
      _ProductSearchResultsScreenState();
}

class _ProductSearchResultsScreenState
    extends State<ProductSearchResultsScreen> {
  final List<String> _activeFilters = ['Available Now', 'Under ₹5'];

  @override
  Widget build(BuildContext context) {
    // Simulated results
    final bool hasResults = widget.query.toLowerCase() != 'empty';

    return Scaffold(
      backgroundColor: KartColors.surface,
      appBar: AppBar(
        title: TextField(
          decoration: InputDecoration(
            hintText: 'Search...',
            filled: true,
            fillColor: KartColors.canvas,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
          ),
          controller: TextEditingController(text: widget.query),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.tune_rounded), onPressed: () {}),
        ],
      ),
      body: Column(
        children: [
          _buildFilterChips(),
          const Divider(height: 1, color: KartColors.line),
          Expanded(
            child: hasResults ? _buildResultsList() : _buildEmptyState(),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Text(
            '12 results',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: KartColors.ink,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: _activeFilters.map((filter) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8, top: 12, bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: KartColors.ink,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Text(
                          filter,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: () =>
                              setState(() => _activeFilters.remove(filter)),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultsList() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 12,
      separatorBuilder: (context, index) => const SizedBox(height: 16),
      itemBuilder: (context, index) {
        return Row(
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: KartColors.canvas,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.image_rounded, color: KartColors.muted),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Example Product',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Main Canteen',
                    style: TextStyle(fontSize: 13, color: KartColors.muted),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '₹3.50',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: KartColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              height: 36,
              width: 36,
              decoration: const BoxDecoration(
                color: KartColors.canvas,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add_rounded, color: KartColors.ink),
            ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.search_off_rounded,
            size: 64,
            color: KartColors.muted,
          ),
          const SizedBox(height: 16),
          const Text(
            'No products found',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Try searching for something else\nor clear your filters.',
            textAlign: TextAlign.center,
            style: TextStyle(color: KartColors.muted),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () => setState(() => _activeFilters.clear()),
            style: OutlinedButton.styleFrom(
              foregroundColor: KartColors.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            child: const Text('Clear Filters'),
          ),
        ],
      ),
    );
  }
}
