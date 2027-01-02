import 'dart:async';

import 'package:flutter/material.dart';

import '../food_business/food_repository.dart' show describeError;
import '../food_business/food_ui.dart';
import '../theme/app_colors.dart';
import 'charity_request_food_screen.dart';
import 'live_repository.dart';
import 'live_widgets.dart';
import 'request_models.dart';

/// Food Charity, step 1: "choose a food business to request donate or discount".
class CharityBusinessesScreen extends StatefulWidget {
  const CharityBusinessesScreen({super.key});

  @override
  State<CharityBusinessesScreen> createState() => _CharityBusinessesScreenState();
}

class _CharityBusinessesScreenState extends State<CharityBusinessesScreen> {
  List<FoodBusiness> _all = [];
  String _query = '';
  bool _loading = true;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    // Stock changes all day, so the counts are refreshed now and then.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    try {
      final list = await LiveRepository.foodBusinesses();
      if (!mounted) return;
      setState(() {
        _all = list;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() {
        _error = describeError(e);
        _loading = false;
      });
    }
  }

  List<FoodBusiness> get _visible {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _all;
    return _all
        .where((b) =>
            b.name.toLowerCase().contains(q) || b.address.toLowerCase().contains(q))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return RequestsPage(
      barSubtitle: 'Request food',
      title: 'Choose a food business',
      description: 'Pick who you want to request donated or discounted food from.',
      body: Column(
        children: [
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Search by name or area',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final list = _visible;
    if (list.isEmpty) {
      return EmptyView(
        icon: Icons.storefront_outlined,
        title: _all.isEmpty ? 'No food businesses yet' : 'No match',
        message: _all.isEmpty
            ? 'Approved food businesses will show up here.'
            : 'Try another name or area.',
      );
    }
    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () => _load(quiet: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: list.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) => _card(list[i]),
      ),
    );
  }

  Widget _card(FoodBusiness b) {
    final nothing = b.donateItems == 0;
    return SoftCard(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CharityRequestFoodScreen(business: b)),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: AppColors.softGreen,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.storefront_outlined, color: AppColors.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  b.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.dark,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  b.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    PillTag(
                      text: nothing ? 'Nothing available' : '${b.donateItems} to donate',
                      background: nothing ? StatusColors.mutedBg : AppColors.softGreen,
                      foreground: nothing ? StatusColors.mutedFg : AppColors.green,
                    ),
                    if (b.discountItems > 0)
                      PillTag(
                        text: '${b.discountItems} discounted',
                        background: StatusColors.waitingBg,
                        foreground: StatusColors.waitingFg,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.hint),
        ],
      ),
    );
  }
}
