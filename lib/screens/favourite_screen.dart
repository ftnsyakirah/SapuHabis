import 'package:flutter/material.dart';

import '../FoodCharity/request_repository.dart' show kApiBaseUrl;
import '../service/catalog_api.dart';
import 'favourite_store.dart';
import '../service/order_api.dart' show Order;
import '../service/order_store.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';
import 'checkout_screen.dart';
import 'inventory_screen.dart' show ListingTile;

/// Listings saved with the heart icon on the Inventory tab.
class FavouriteScreen extends StatelessWidget {
  const FavouriteScreen({super.key});

  Future<void> _reserve(BuildContext context, CatalogItem item) async {
    final order = await Navigator.push<Order?>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(item: item, baseUrl: kApiBaseUrl),
      ),
    );
    if (order != null && order.isPaid) {
      OrderStore.instance.addPaidOrder(order);
      fcShellTab.value = 1; // jump to Orders
    }
    fcInventoryRefresh.value++;  
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear favourites?'),
        content: const Text('All saved items will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Clear')),
        ],
      ),
    );
    if (ok == true) FavouriteStore.instance.clear();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FavouriteStore.instance,
      builder: (context, _) {
        final items = FavouriteStore.instance.all;
        return Scaffold(
          backgroundColor: fcCream,
          body: SafeArea(
            child: Column(children: [
              Row(children: [
                const Expanded(
                  child: FcPageHeader(
                    title: 'Favourite',
                    subtitle: 'Supermarkets and items you saved.',
                  ),
                ),
                if (items.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: TextButton(
                      onPressed: () => _confirmClear(context),
                      child: const Text('Clear',
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB3402D))),
                    ),
                  ),
              ]),
              Expanded(
                child: items.isEmpty
                    ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const FcEmptyState(
                          icon: Icons.favorite_border,
                          message: 'No favourites yet.',
                        ),
                        TextButton(
                          onPressed: () => fcShellTab.value = 2,
                          child: const Text('Browse inventory',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700, color: AppColors.green)),
                        ),
                        const SizedBox(height: 60),
                      ])
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => Dismissible(
                          key: ValueKey('fav-${items[i].id}'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => FavouriteStore.instance.remove(items[i].id),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8DCD5),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.delete_outline, color: Color(0xFFB3402D)),
                          ),
                          child: ListingTile(
                            item: items[i],
                            onReserve: () => _reserve(context, items[i]),
                          ),
                        ),
                      ),
              ),
            ]),
          ),
        );
      },
    );
  }
}
