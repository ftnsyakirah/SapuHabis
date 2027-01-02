import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../food_business/food_ui.dart';
import '../theme/app_colors.dart';

/// One database table to listen to, limited to rows where [column] = [value].
class LiveSource {
  final String table, column;
  final Object value;
  const LiveSource(this.table, this.column, this.value);
}

/// Calls [onChange] when the database changes, so a screen can reload itself.
///
///  * Supabase Realtime pushes a message the moment a row changes
///    (this is what makes the list update "live").
///  * A timer also reloads every [pollEvery] as a safety net, in case the
///    connection drops or Realtime is not switched on for the table.
class LiveRefresher {
  LiveRefresher({
    required this.sources,
    required this.onChange,
    this.pollEvery = const Duration(seconds: 15),
  });

  final List<LiveSource> sources;
  final VoidCallback onChange;
  final Duration pollEvery;

  /// true while the Realtime connection is working (drives the "Live" badge).
  final ValueNotifier<bool> isLive = ValueNotifier<bool>(false);

  RealtimeChannel? _channel;
  Timer? _poll;
  Timer? _debounce;
  bool _disposed = false;

  void start() {
    try {
      var channel = Supabase.instance.client
          .channel('live-${DateTime.now().microsecondsSinceEpoch}');
      for (final s in sources) {
        channel = channel.onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: s.table,
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: s.column,
            value: s.value,
          ),
          callback: (_) => _changed(),
        );
      }
      _channel = channel.subscribe((status, error) {
        if (_disposed) return;
        isLive.value = status == RealtimeSubscribeStatus.subscribed;
      });
    } catch (_) {
      isLive.value = false; // the timer below still keeps the screen fresh
    }
    _poll = Timer.periodic(pollEvery, (_) {
      if (!_disposed) onChange();
    });
  }

  /// Several changes in a row (e.g. 5 items requested at once) reload once.
  void _changed() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!_disposed) onChange();
    });
  }

  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    _poll?.cancel();
    final c = _channel;
    if (c != null) {
      Supabase.instance.client.removeChannel(c);
    }
    isLive.dispose();
  }
}

/// Small "● Live" label. Green when Realtime is connected.
class LiveBadge extends StatelessWidget {
  final ValueListenable<bool> live;
  const LiveBadge({super.key, required this.live});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: live,
      builder: (_, on, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? AppColors.green : AppColors.hint,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            on ? 'Live' : 'Auto-refresh',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: on ? AppColors.green : AppColors.textGrey,
            ),
          ),
        ],
      ),
    );
  }
}

/// Page frame for the charity screens (same top bar as the food business).
class RequestsPage extends StatelessWidget {
  final String barSubtitle, title, description;
  final Widget body;
  final Widget? trailing; // shown on the title row, e.g. a LiveBadge
  final Widget? bottom; // fixed at the bottom, e.g. the Confirm button

  const RequestsPage({
    super.key,
    required this.barSubtitle,
    required this.title,
    required this.description,
    required this.body,
    this.trailing,
    this.bottom,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              AppTopBar(subtitle: barSubtitle),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.dark,
                      ),
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 8), trailing!],
                ],
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: const TextStyle(fontSize: 13, color: AppColors.textGrey),
              ),
              const SizedBox(height: 14),
              Expanded(child: body),
              if (bottom != null) ...[
                const SizedBox(height: 10),
                bottom!,
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Green full-width button used at the bottom of the request screens.
class WideButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  final bool outlined;

  const WideButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.busy = false,
    this.outlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: outlined ? AppColors.green : Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          );
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: outlined
          ? OutlinedButton(
              onPressed: busy ? null : onPressed,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.green,
                side: const BorderSide(color: AppColors.green),
                shape: shape,
              ),
              child: child,
            )
          : ElevatedButton(
              onPressed: busy ? null : onPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.border,
                elevation: 0,
                shape: shape,
              ),
              child: child,
            ),
    );
  }
}

/// Colours for the status pills.
class StatusColors {
  static const waitingBg = FoodUi.amberSoft;
  static const waitingFg = FoodUi.amber;
  static const doneBg = AppColors.softGreen;
  static const doneFg = AppColors.green;
  static const mutedBg = Color(0xFFEDE8DA);
  static const mutedFg = AppColors.textGrey;
}

void showMessage(BuildContext context, String text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}
