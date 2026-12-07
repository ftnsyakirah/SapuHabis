import 'package:flutter/material.dart';

import '../widgets/fc_common.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: fcCream,
      body: SafeArea(
        child: Column(
          children: [
            FcPageHeader(
              title: 'Inventory',
              subtitle: 'Surplus food available to claim.',
            ),
            Expanded(
              child: FcEmptyState(
                icon: Icons.shopping_cart_outlined,
                message: 'Nothing in your inventory yet.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
