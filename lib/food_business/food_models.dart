// Data models + sample data for the Food Business screens.
// Replace the sample lists with your backend calls later.

class InventoryItem {
  final String name;
  final String detail;
  final String image;
  final double price;
  const InventoryItem(this.name, this.detail, this.image, {this.price = 3.40});
}

class DonationRequest {
  final String name;
  final String image;
  final String requestedBy;
  final int quantity;
  const DonationRequest(this.name, this.image, this.requestedBy, this.quantity);
}

const sellItems = [
  InventoryItem('Sliced Bread', '50 packs · 12 Oct 2025', 'assets/images/bread.jpg'),
  InventoryItem('Fresh Milk', '30 bottles · 11 Oct 2025', 'assets/images/milk.jpg'),
  InventoryItem('Yogurt', '75 packs · 14 Oct 2025', 'assets/images/yogurt.jpg'),
  InventoryItem('Chicken Sandwich', '40 packs · 13 Oct 2025', 'assets/images/sandwich.jpg'),
  InventoryItem('Rice', '40 packs · 13 Oct 2025', 'assets/images/rice.jpg'),
  InventoryItem('Juice box', '40 packs · 13 Oct 2025', 'assets/images/juice.jpg'),
  InventoryItem('Snack', '40 packs · 13 Oct 2025', 'assets/images/snack.jpg'),
  InventoryItem('Layer cake', '40 packs · 13 Oct 2025', 'assets/images/cake.jpg'),
];

const donationRequests = [
  DonationRequest('Sliced Bread', 'assets/images/bread.jpg', 'Rumah Anak Yatim Pulai', 30),
  DonationRequest('Rice', 'assets/images/rice.jpg', 'Rumah Anak Yatim Pulai', 30),
  DonationRequest('Juice box', 'assets/images/juice.jpg', 'Rumah Anak Yatim Pulai', 30),
  DonationRequest('Snack', 'assets/images/snack.jpg', 'Rumah Anak Yatim Pulai', 30),
  DonationRequest('Layer cake', 'assets/images/cake.jpg', 'Rumah Anak Yatim Pulai', 30),
  DonationRequest('Layer cake', 'assets/images/cake.jpg', 'Rumah Anak Yatim Pulai', 30),
  DonationRequest('Layer cake', 'assets/images/cake.jpg', 'Rumah Anak Yatim Pulai', 30),
];
