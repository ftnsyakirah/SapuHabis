import 'package:flutter/material.dart';

import '../service/charity_inventory_api.dart';
import '../service/charity_cart_store.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';
import '../service/catalog_api.dart';
import 'favourite_store.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _CartItem {
  final CharityInventoryItem item;
  int quantity;

  _CartItem({
    required this.item,
    required this.quantity,
  });
}

class _InventoryScreenState extends State<InventoryScreen> {
  late final CharityInventoryService _api;

  final TextEditingController _searchController = TextEditingController();

  List<CharityInventoryItem> _items = [];
  final Map<int, _CartItem> _cart = {};
  final Set<int> _favourites = {};

  CharityInventoryItem? _selectedItem;

  bool _showCart = false;
  bool _loading = true;
  String? _error;
  String _search = '';
  bool _freeOnly = false;
  int _selectedQuantity = 1;

  @override
  void initState() {
    super.initState();
    _api = CharityInventoryService();
    _loadInventory();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _api.dispose();
    super.dispose();
  }

  Future<void> _loadInventory() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items = await _api.fetchInventory();

      if (!mounted) return;

      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  List<CharityInventoryItem> get _filteredItems {
    return _items.where((item) {
      final search = _search.toLowerCase();

      final matchesSearch =
          item.foodName.toLowerCase().contains(search) ||
          item.businessName.toLowerCase().contains(search);

      final matchesFree = !_freeOnly || item.isFree;

      return matchesSearch && matchesFree;
    }).toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
  }

  int get _cartCount =>
      _cart.values.fold(0, (sum, entry) => sum + entry.quantity);

  double get _cartTotal => _cart.values.fold(
        0,
        (sum, entry) =>
            sum + entry.item.discountedPrice * entry.quantity,
      );

  void _openDetails(CharityInventoryItem item) {
    setState(() {
      _selectedItem = item;
      _selectedQuantity = 1;
      _showCart = false;
    });
  }

void _addToCart(CharityInventoryItem item) {
  try {
    CharityCartStore.instance.addItem(
      item,
      _selectedQuantity,
    );

    setState(() {
      _selectedItem = null;
      _selectedQuantity = 1;
    });

    _showMessage('${item.foodName} added to My Requests cart!');
  } catch (e) {
    _showMessage(e.toString().replaceFirst('Exception: ', ''));
  }
}

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.green,
      ),
    );
  }

  void _toggleFavourite(int id) {
    setState(() {
      if (!_favourites.add(id)) {
        _favourites.remove(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fcCream,
      body: SafeArea(
        child: _showCart
            ? _cartView()
            : _selectedItem != null
                ? _detailsView(_selectedItem!)
                : _inventoryView(),
      ),
    );
  }

  // ---------------- INVENTORY VIEW ----------------

  Widget _inventoryView() {
    return Column(
      children: [
        const FcPageHeader(
          title: 'Inventory',
          subtitle: 'Surplus food available to claim.',
        ),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: TextField(
            controller: _searchController,
            onChanged: (value) {
              setState(() => _search = value);
            },
            decoration: InputDecoration(
              hintText: 'Search food or store...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Free only'),
                selected: _freeOnly,
                onSelected: (value) {
                  setState(() => _freeOnly = value);
                },
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  setState(() => _showCart = true);
                },
                icon: const Icon(Icons.shopping_cart_outlined),
                label: Text('Cart ($_cartCount)'),
              ),
            ],
          ),
        ),

        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? Center(
                      child: TextButton(
                        onPressed: _loadInventory,
                        child: const Text('Could not load items. Try again'),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadInventory,
                      child: GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.68,
                        ),
                        itemCount: _filteredItems.length,
                        itemBuilder: (context, index) {
                          return _foodCard(_filteredItems[index]);
                        },
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _foodCard(CharityInventoryItem item) {
    return InkWell(
      onTap: () => _openDetails(item),
      child: Container(
        decoration: fcBox(14),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  _foodImage(item),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      onPressed: () => _toggleFavourite(item.id),
                      icon: Icon(
                        _favourites.contains(item.id)
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: Colors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Text(
              item.foodName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),

            Text(
              item.businessName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),

            Text(
              item.priceLabel,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.green,
              ),
            ),

            Text(
              item.isExpired ? 'Expired' : item.expiryLabel,
              style: TextStyle(
                fontSize: 10,
                color: item.isExpired ? Colors.red : Colors.grey,
              ),
            ),

            const SizedBox(height: 6),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => _openDetails(item),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text('View'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- DETAILS VIEW ----------------

  Widget _detailsView(CharityInventoryItem item) {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () {
                setState(() => _selectedItem = null);
              },
              icon: const Icon(Icons.arrow_back),
            ),
            const Spacer(),
            const Text(
              'Food Details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Spacer(),
            IconButton(
              onPressed: () => _toggleFavourite(item.id),
              icon: Icon(
                _favourites.contains(item.id)
                    ? Icons.favorite
                    : Icons.favorite_border,
              ),
            ),
          ],
        ),

        SizedBox(
          height: 220,
          child: _foodImage(item),
        ),

        const SizedBox(height: 16),

        Text(
          item.priceLabel,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppColors.green,
          ),
        ),

        if (item.discountPercent > 0)
          Text('${item.discountPercent}% OFF'),

        const SizedBox(height: 8),

        Text(
          item.foodName,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),

        Text(item.businessName),

        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: fcBox(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Expiry: ${item.expiryLabel}'),
              Text('Available: ${item.quantity} ${item.unit}'),
              Text('Status: ${item.status}'),
            ],
          ),
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            IconButton(
              onPressed: _selectedQuantity > 1
                  ? () => setState(() => _selectedQuantity--)
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),

            Text(
              '$_selectedQuantity',
              style: const TextStyle(fontSize: 18),
            ),

            IconButton(
              onPressed: _selectedQuantity < item.quantity
                  ? () => setState(() => _selectedQuantity++)
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),

            const Spacer(),

            ElevatedButton(
              onPressed: item.canRequest
                  ? () => _addToCart(item)
                  : null,
              child: const Text('Add to Cart'),
            ),
          ],
        ),
      ],
    );
  }

  // ---------------- CART VIEW ----------------

  Widget _cartView() {
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => setState(() => _showCart = false),
              icon: const Icon(Icons.arrow_back),
            ),
            const Text(
              'My Cart',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        Expanded(
          child: _cart.isEmpty
              ? const Center(child: Text('Your cart is empty'))
              : ListView(
                  children: _cart.values.map((entry) {
                    return ListTile(
                      title: Text(entry.item.foodName),
                      subtitle: Text(
                        '${entry.quantity} × ${entry.item.priceLabel}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          setState(() {
                            _cart.remove(entry.item.id);
                          });
                        },
                      ),
                    );
                  }).toList(),
                ),
        ),

        Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              Text(
                'Total: RM ${_cartTotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _cart.isEmpty ? null : () {
                    _showMessage(
                      'Cart ready. Request submission will be connected next.',
                    );
                  },
                  child: const Text('Proceed'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _foodImage(CharityInventoryItem item) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: item.imageUrl != null && item.imageUrl!.isNotEmpty
          ? Image.network(
              item.imageUrl!,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) =>
                  const Center(child: Icon(Icons.fastfood, size: 45)),
            )
          : const Center(child: Icon(Icons.fastfood, size: 45)),
    );
  }
}
/// One listing row. Also used by the Favourite screen.
class ListingTile extends StatelessWidget {
  final CatalogItem item;
  final VoidCallback onReserve;
  const ListingTile({super.key, required this.item, required this.onReserve});

  @override
  Widget build(BuildContext context) {
    final soon = item.expiryAt.difference(DateTime.now()).inHours < 3;
    return ListenableBuilder(
      listenable: FavouriteStore.instance,
      builder: (context, _) {
        final fav = FavouriteStore.instance.isFavourite(item.id);
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: fcBox(14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFFF1E7D2),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: item.imageUrl == null
                  ? const Icon(Icons.fastfood, color: AppColors.dark)
                  : Image.network(item.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.fastfood, color: AppColors.dark)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.dark)),
                const SizedBox(height: 2),
                Text(item.business.name,
                    style: const TextStyle(fontSize: 10, color: AppColors.textGrey)),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  FcChip(item.expiryLabel,
                      bg: soon ? const Color(0xFFF8DCD5) : fcMint,
                      fg: soon ? const Color(0xFFB3402D) : AppColors.dark),
                  FcChip(item.isSoldOut ? 'Sold out' : '${item.quantityLeft} left',
                      bg: fcMint, fg: AppColors.dark),
                  if (item.isDonation)
                    const FcChip('Free donation', bg: AppColors.lime, fg: AppColors.dark),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              GestureDetector(
                onTap: () => FavouriteStore.instance.toggle(item),
                child: Icon(fav ? Icons.favorite : Icons.favorite_border,
                    size: 20, color: fav ? const Color(0xFFE5483C) : AppColors.textGrey),
              ),
              const SizedBox(height: 6),
              Text(item.priceLabel,
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.dark)),
              if (item.originalPrice > item.price)
                Text('RM ${item.originalPrice.toStringAsFixed(2)}',
                    style: const TextStyle(
                        fontSize: 9,
                        color: AppColors.textGrey,
                        decoration: TextDecoration.lineThrough)),
              const SizedBox(height: 6),
              SizedBox(
                height: 28,
                child: ElevatedButton(
                  onPressed: item.isSoldOut ? null : onReserve,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: Text(item.isDonation || item.price == 0 ? 'Reserve' : 'Buy',
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ]),
        );
      },
    );
  }
}
