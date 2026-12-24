import 'package:flutter/material.dart';

import '../widgets/fc_common.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: fcCream,
      body: SafeArea(
        child: Column(
          children: [
            FcPageHeader(
              title: 'More',
              subtitle: 'Settings, help and your account.',
            ),
            Expanded(
              child: FcEmptyState(
                icon: Icons.more_horiz,
                message: 'Nothing here yet.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
