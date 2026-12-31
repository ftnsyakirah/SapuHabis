import 'package:flutter/material.dart';

import '../service/profile_store.dart';
import '../theme/app_colors.dart';
import '../widgets/fc_common.dart';
import 'profile_screen.dart';

/// Settings hub: profile, shortcuts and about.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: fcCream,
      body: SafeArea(
        child: Column(
          children: [
            const FcPageHeader(
              title: 'Settings',
              subtitle: 'Your profile, preferences and help.',
            ),
            Expanded(
              child: AnimatedBuilder(
                animation: ProfileStore.instance,
                builder: (context, _) => ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    _profileCard(context),
                    const SizedBox(height: 14),
                    _tile(
                      icon: Icons.receipt_long_rounded,
                      title: 'My orders',
                      subtitle: 'Pending, scheduled and past pickups',
                      onTap: () => fcShellTab.value = 1,
                    ),
                    _tile(
                      icon: Icons.favorite_rounded,
                      title: 'Favourites',
                      subtitle: 'Shops and items you saved',
                      onTap: () => fcShellTab.value = 3,
                    ),
                    _tile(
                      icon: Icons.info_outline_rounded,
                      title: 'About SapuHabis',
                      subtitle: 'Rescuing surplus food, one pickup at a time',
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: 'SapuHabis',
                        applicationVersion: '1.0',
                        children: const [
                          Text('Connects shops with surplus food to charities that collect it nearby. '
                              'Built by team 404NotFound.'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileCard(BuildContext context) {
    final p = ProfileStore.instance.profile;
    final String title;
    final String initial;
    final String detail;
    if (p == null) {
      title = 'Set up your profile';
      initial = '?';
      detail = 'Add your charity details and pickup address to see how far each shop is.';
    } else {
      title = p.name;
      initial = p.name.trim().substring(0, 1).toUpperCase();
      detail = p.hasLocation
          ? '${p.address ?? ''}\nWithin ${p.maxDistanceKm} km of you'
          : 'Add a pickup address to see nearby shops';
    }
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: p == null ? AppColors.lime : fcCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: fcLine),
        ),
        child: Row(children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.dark,
            child: Text(
              initial,
              style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.dark)),
              const SizedBox(height: 3),
              Text(
                detail,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textGrey, height: 1.35),
              ),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textGrey),
        ]),
      ),
    );
  }

  Widget _tile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: fcBox(14),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: fcMint, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: AppColors.dark),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.dark)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textGrey),
      ),
    );
  }
}
