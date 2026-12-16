import 'package:flutter/foundation.dart';

import '../service/catalog_api.dart';

/// Shared list of saved listings. Inventory and Favourite both use it, so a
/// heart tapped on one screen shows on the other straight away.
/// (In memory only: it resets when the app restarts.)
class FavouriteStore extends ChangeNotifier {
  FavouriteStore._();
  static final FavouriteStore instance = FavouriteStore._();

  final Map<int, CatalogItem> _items = {};

  List<CatalogItem> get all => _items.values.toList().reversed.toList();
  int get count => _items.length;

  bool isFavourite(int id) => _items.containsKey(id);

  void toggle(CatalogItem item) {
    if (_items.remove(item.id) == null) _items[item.id] = item;
    notifyListeners();
  }

  void remove(int id) {
    if (_items.remove(id) != null) notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}
