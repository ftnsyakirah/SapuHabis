import 'dart:async';

import 'package:flutter/material.dart';

import '../FoodCharity/request_repository.dart' show kApiBaseUrl;
import '../service/catalog_api.dart';
import 'favourite_store.dart';
import '../service/order_api.dart' show Order;
import '../service/order_store.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';
import 'checkout_screen.dart';

/// Surplus food available to claim: live search, category filter, sorting,
/// pull to refresh, infinite scroll, favourites and reserve / pay.
class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late final CatalogService _api;
  final _searchCtrl = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  CatalogSort _sort = CatalogSort.nearestExpiry;
  String? _category; // null = All
  bool _donationsOnly = false;
  List<String> _categories = [];

  List<CatalogItem> _items = [];
  int _page = 1;
  int _total = 0;
  bool _hasNext = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _api = CatalogService(baseUrl: kApiBaseUrl);
    fcInventoryRefresh.addListener(_load);
    _scroll.addListener(() {
      if (_scroll.hasClients &&
          _scroll.position.pixels >= _scroll.position.maxScrollExtent - 250) {
        _loadMore();
      }
    });
    _loadCategories();
    _load();
  }

  @override
  void dispose() {
   fcInventoryRefresh.removeListener(_load);
    _debounce?.cancel();
    _searchCtrl.dispose();
    _scroll.dispose();
    _api.dispose();
    super.dispose();
  }

  CatalogFilters get _filters => CatalogFilters(
        categories: _category == null ? null : {_category!},
        listingType: _donationsOnly ? 'donation' : null,
      );

  Future<void> _loadCategories() async {
    try {
      final f = await _api.facets();
      if (mounted) setState(() => _categories = f.categories.map((c) => c.name).toList());
    } catch (_) {}
  }

  Future<void> _load() async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = null;
    });
    try {
      final r = await _api.search(
        query: _searchCtrl.text,
        filters: _filters,
        sort: _sort,
        page: 1,
      );
      if (!mounted || id != _requestId) return;
      setState(() {
        _items = r.items;
        _page = r.page;
        _total = r.total;
        _hasNext = r.hasNext;
        _loading = false;
      });
    } on CatalogApiException catch (e) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {                          
      if (!mounted || id != _requestId) return;
      setState(() {
        _error = 'Something went wrong';
        _loading = false;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasNext) return;
    final id = _requestId;
    setState(() => _loadingMore = true);
    try {
      final r = await _api.search(
        query: _searchCtrl.text,
        filters: _filters,
        sort: _sort,
        page: _page + 1,
      );
      if (!mounted || id != _requestId) return;
      setState(() {
        _items = [..._items, ...r.items];
        _page = r.page;
        _hasNext = r.hasNext;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearch(String _) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  Future<void> _reserve(CatalogItem item) async {
    final order = await Navigator.push<Order?>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(item: item, baseUrl: kApiBaseUrl),
      ),
    );
    if (!mounted) return;
    if (order != null && order.isPaid) {
      OrderStore.instance.addPaidOrder(order); // shows on the Orders tab
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: const Text('Order placed. See it in Orders.'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.green,
          action: SnackBarAction(
            label: 'View',
            textColor: Colors.white,
            onPressed: () => fcShellTab.value = 1,
          ),
        ));
    }
    _load(); // stock changed, refresh
  }

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fcCream,
      body: SafeArea(
        child: Column(children: [
          const FcPageHeader(
            title: 'Inventory',
            subtitle: 'Surplus food available to claim.',
          ),
          _searchRow(),
          const SizedBox(height: 10),
          _chips(),
          const SizedBox(height: 8),
          _resultsBar(),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.green,
              onRefresh: _load,
              child: _body(),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _searchRow() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Container(
          height: 44,
          decoration: fcBox(14),
          child: TextField(
            controller: _searchCtrl,
            onChanged: _onSearch,
            onSubmitted: (_) {
              _debounce?.cancel();
              _load();
            },
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 13, color: AppColors.dark),
            decoration: InputDecoration(
              hintText: 'Search bread, milk, halal...',
              hintStyle: const TextStyle(fontSize: 13, color: AppColors.textGrey),
              prefixIcon: const Icon(Icons.search, size: 20, color: AppColors.textGrey),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close, size: 18, color: AppColors.textGrey),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                        _load();
                      },
                    ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      );

  Widget _chips() {
    final cats = ['All', ..._categories];
    return SizedBox(
      height: 32,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        children: [
          _chip('Free only', _donationsOnly, () {
            setState(() => _donationsOnly = !_donationsOnly);
            _load();
          }, icon: Icons.volunteer_activism_outlined),
          for (final c in cats)
            _chip(
              _cap(c),
              c == 'All' ? _category == null : _category == c,
              () {
                setState(() => _category = c == 'All' ? null : c);
                _load();
              },
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.green : fcCard,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.green : fcLine),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: selected ? Colors.white : AppColors.dark),
              const SizedBox(width: 5),
            ],
            Text(label,
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? Colors.white : AppColors.dark)),
          ]),
        ),
      ),
    );
  }

  Widget _resultsBar() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(_loading ? 'Searching...' : '$_total item${_total == 1 ? '' : 's'}',
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.dark)),
          PopupMenuButton<CatalogSort>(
            tooltip: 'Sort',
            color: Colors.white,
            onSelected: (v) {
              setState(() => _sort = v);
              _load();
            },
            itemBuilder: (_) => [
              for (final s in CatalogSort.values)
                if (!s.needsLocation) // no GPS yet, so hide "Nearest to me"
                  PopupMenuItem(
                    value: s,
                    child: Row(children: [
                      Icon(s == _sort ? Icons.check : null,
                          size: 16, color: AppColors.green),
                      const SizedBox(width: 8),
                      Text(s.label, style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
            ],
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.swap_vert_rounded, size: 16, color: AppColors.dark),
              const SizedBox(width: 4),
              Text(_sort.label,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.dark)),
            ]),
          ),
        ]),
      );

  Widget _body() {
    if (_loading) {
      return ListView(children: const [
        SizedBox(height: 80),
        Center(child: CircularProgressIndicator(color: AppColors.green)),
      ]);
    }
    if (_error != null) {
      return ListView(children: [
        const SizedBox(height: 60),
        const FcEmptyState(icon: Icons.cloud_off_rounded, message: 'Could not reach the server.'),
        Center(
          child: TextButton(
            onPressed: _load,
            child: const Text('Try again',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.green)),
          ),
        ),
      ]);
    }
    if (_items.isEmpty) {
      return ListView(children: const [
        SizedBox(height: 60),
        FcEmptyState(icon: Icons.search_off_rounded, message: 'No items match your search.'),
      ]);
    }
    return ListView.separated(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
      itemCount: _items.length + (_loadingMore ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        if (i >= _items.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.green)),
            ),
          );
        }
        return ListingTile(item: _items[i], onReserve: () => _reserve(_items[i]));
      },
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
