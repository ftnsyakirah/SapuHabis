import 'package:flutter/material.dart';

import '../widgets/fc_common.dart';

class FavouriteScreen extends StatelessWidget {
  const FavouriteScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: fcCream,
      body: SafeArea(
        child: Column(
          children: [
            FcPageHeader(
              title: 'Favourite',
              subtitle: 'Supermarkets and items you saved.',
            ),
            Expanded(
              child: FcEmptyState(
                icon: Icons.favorite_border,
                message: 'No favourites yet.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
