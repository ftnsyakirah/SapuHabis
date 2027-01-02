import 'package:flutter/foundation.dart';

import 'charity_inventory_api.dart';

class CharityCartItem {
  final CharityInventoryItem item;
  int quantity;

  CharityCartItem({
    required this.item,
    required this.quantity,
  });

  double get subtotal => item.discountedPrice * quantity;
}

class CharityCartStore extends ChangeNotifier {
  CharityCartStore._();

  static final CharityCartStore instance = CharityCartStore._();

  final Map<int, CharityCartItem> _items = {};

  List<CharityCartItem> get items =>
      List.unmodifiable(_items.values);

  int get itemCount =>
      _items.values.fold(0, (sum, entry) => sum + entry.quantity);

  double get total =>
      _items.values.fold(0, (sum, entry) => sum + entry.subtotal);

  bool get isEmpty => _items.isEmpty;

  bool contains(int itemId) => _items.containsKey(itemId);

  void addItem(CharityInventoryItem item, int quantity) {
    if (!item.canRequest) {
      throw Exception('This item is expired or sold out.');
    }

    if (quantity <= 0) {
      throw Exception('Quantity must be greater than zero.');
    }

    final existing = _items[item.id];
    final currentQuantity = existing?.quantity ?? 0;

    if (currentQuantity + quantity > item.quantity) {
      throw Exception('Not enough stock available.');
    }

    if (existing == null) {
      _items[item.id] = CharityCartItem(
        item: item,
        quantity: quantity,
      );
    } else {
      existing.quantity += quantity;
    }

    notifyListeners();
  }

  void updateQuantity(int itemId, int quantity) {
    final entry = _items[itemId];
    if (entry == null) return;

    if (quantity <= 0) {
      removeItem(itemId);
      return;
    }

    if (!entry.item.canRequest || quantity > entry.item.quantity) {
      throw Exception('Invalid quantity or unavailable item.');
    }

    entry.quantity = quantity;
    notifyListeners();
  }

  void removeItem(int itemId) {
    _items.remove(itemId);
    notifyListeners();
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }
}