import 'package:flutter/material.dart';
import '../FoodCharity/screen_dashboard.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';
import 'favourite_screen.dart';
import 'inventory_screen.dart';
import 'more_screen.dart';
import 'orders_screen.dart';

/// The main screen with the bottom tabs. The selected tab lives in
/// [fcShellTab], so any screen can switch it, then pop back to here.
class MainShell extends StatelessWidget {
  const MainShell({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: fcShellTab,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(
          index: index,
          children: const [
            FoodCharityDashboard(showBottomNav: false),
            OrdersScreen(),
            InventoryScreen(),
            FavouriteScreen(),
            MoreScreen(),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: index,
          type: BottomNavigationBarType.fixed,
          backgroundColor: fcCard,
          selectedItemColor: AppColors.dark,
          unselectedItemColor: AppColors.textGrey,
          selectedFontSize: 10,
          unselectedFontSize: 10,
          onTap: (i) => fcShellTab.value = i,
          items: const [
            BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined),
                activeIcon: Icon(Icons.home),
                label: 'Dashboard'),
            BottomNavigationBarItem(
                icon: Icon(Icons.assignment_outlined),
                activeIcon: Icon(Icons.assignment),
                label: 'Orders'),
            BottomNavigationBarItem(
                icon: Icon(Icons.shopping_cart_outlined),
                activeIcon: Icon(Icons.shopping_cart),
                label: 'Inventory'),
            BottomNavigationBarItem(
                icon: Icon(Icons.favorite_border),
                activeIcon: Icon(Icons.favorite),
                label: 'Favourite'),
            BottomNavigationBarItem(
                icon: Icon(Icons.settings_outlined),
                activeIcon: Icon(Icons.settings),
                label: 'Settings'),
          ],
        ),
      ),
    );
  }
}
