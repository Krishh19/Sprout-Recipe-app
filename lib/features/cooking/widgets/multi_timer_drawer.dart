import 'dart:async';
import 'package:flutter/material.dart';
import '../../../design/colors.dart';
import '../../../models/cooking_timer.dart';
import '../../../design/components/sprout_bouncy_tap.dart';
import '../../../design/radii.dart';
import '../../../design/sprout_haptics.dart';
import '../../../design/typography.dart';
import '../../../services/notification_service.dart';

class CookingTimerItem {
  final CookingTimer timer;
  final int remainingSeconds;

  CookingTimerItem(this.timer, DateTime now)
    : remainingSeconds = timer.remainingAt(now);

  int get id => timer.notificationId;
  String get label => timer.label;
  int get totalSeconds => timer.totalSeconds;
  bool get isRunning => timer.deadline != null && remainingSeconds > 0;
  bool get isCompleted => remainingSeconds == 0;
}

class MultiTimerController extends ValueNotifier<List<CookingTimerItem>> {
  final String recipeTitle;
  final VoidCallback? onChanged;
  final DateTime Function() _now;

  Timer? _ticker;
  final Map<int, CookingTimer> _timers = {};

  MultiTimerController({
    required this.recipeTitle,
    this.onChanged,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now, super(const []);

  List<CookingTimer> get snapshots => _timers.values.toList();

  void restore(List<CookingTimer> timers) {
    _timers.addEntries(timers.map((timer) => MapEntry(timer.notificationId, timer)));
    tickOnce();
  }

  void addTimer({required String label, required int durationSeconds}) {
    final seconds = durationSeconds.clamp(10, 7200);
    _update(CookingTimer(
      notificationId: CookingTimer.nextNotificationId(),
      label: label.trim().isEmpty ? 'Timer ${_timers.length + 1}' : label.trim(),
      totalSeconds: seconds,
      pausedSeconds: seconds,
      deadline: _now().add(Duration(seconds: seconds)),
    ));
  }

  void toggleTimer(int id) {
    final timer = _timers[id]!;
    final now = _now();
    final remaining = timer.remainingAt(now);
    final running = timer.deadline != null && remaining > 0;
    final seconds = remaining > 0 ? remaining : timer.totalSeconds;
    _update(CookingTimer(
      notificationId: id,
      label: timer.label,
      totalSeconds: timer.totalSeconds,
      pausedSeconds: seconds,
      deadline: running ? null : now.add(Duration(seconds: seconds)),
    ));
  }

  void removeTimer(int id) {
    final timer = _timers.remove(id);
    if (timer == null) return;
    SproutNotificationService().syncTimer(
      timer.stopped(),
      recipeTitle: recipeTitle,
    );
    tickOnce();
    onChanged?.call();
  }

  void _update(CookingTimer timer) {
    _timers[timer.notificationId] = timer;
    SproutNotificationService().syncTimer(timer, recipeTitle: recipeTitle);
    tickOnce();
    onChanged?.call();
  }

  void tickOnce() {
    final now = _now();
    value = _timers.values.map((timer) => CookingTimerItem(timer, now)).toList();
    if (value.any((timer) => timer.isRunning)) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => tickOnce());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }
}

/// Compact floating horizontal strip displaying active named concurrent timers.
class MultiTimerBar extends StatelessWidget {
  final MultiTimerController controller;
  final Color surfaceColor;
  final Color accentColor;
  final Color borderColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  const MultiTimerBar({
    super.key,
    required this.controller,
    required this.surfaceColor,
    required this.accentColor,
    required this.borderColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
  });

  static Future<void> showAddTimerSheet(
    BuildContext context, {
    required MultiTimerController controller,
  }) async {
    final labelCtrl = TextEditingController();
    int selectedMinutes = 5;
    final isDark = SproutColors.isDarkMode;
    final bg = isDark ? SproutColors.nightSurface : SproutColors.warmPaper;
    final heading = isDark ? SproutColors.nightPrimaryInk : SproutColors.forestGreen;

    const presets = ['Potatoes Boiling', 'Onions Sautéing', 'Simmer Sauce', 'Baking'];
    final sheetAccent =
        isDark ? SproutColors.nightAccent : SproutColors.forestGreen;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                24,
                16,
                24,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: SproutColors.sage.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Text(
                    'Add Concurrent Timer ⏱️',
                    style: TextStyle(
                      fontFamily: 'Fraunces',
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: heading,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: labelCtrl,
                    style: SproutTypography.body(color: SproutColors.primaryInk),
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Timer name (e.g. Pasta Boiling)',
                      hintStyle: SproutTypography.small(color: SproutColors.muted),
                      filled: true,
                      fillColor: isDark ? SproutColors.nightElevatedSurface : SproutColors.softIvory,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: SproutColors.sage.withValues(alpha: 0.3)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: presets.map((p) {
                      return ActionChip(
                        label: Text(p, style: SproutTypography.caption(color: heading, fontWeight: FontWeight.w600)),
                        backgroundColor: isDark ? SproutColors.nightElevatedSurface : SproutColors.softIvory,
                        shape: RoundedRectangleBorder(borderRadius: SproutRadii.borderPill),
                        onPressed: () {
                          SproutHaptics.selection();
                          labelCtrl.text = p;
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Duration', style: SproutTypography.bodyBold(color: heading)),
                      Text(
                        '$selectedMinutes min',
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: sheetAccent,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: selectedMinutes.toDouble(),
                    min: 1,
                    max: 60,
                    divisions: 59,
                    activeColor: sheetAccent,
                    onChanged: (v) {
                      setSheetState(() => selectedMinutes = v.round());
                    },
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark ? SproutColors.nightAccent : SproutColors.forestGreen,
                        foregroundColor: isDark ? const Color(0xFF0A1D12) : Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: SproutRadii.button),
                      ),
                      onPressed: () {
                        SproutHaptics.medium();
                        controller.addTimer(
                          label: labelCtrl.text,
                          durationSeconds: selectedMinutes * 60,
                        );
                        Navigator.of(ctx).pop();
                      },
                      child: Text(
                        'Start Timer',
                        style: SproutTypography.bodyBold(
                          color: isDark ? const Color(0xFF0A1D12) : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ).then((_) => labelCtrl.dispose());
  }

  String _fmt(int secs) {
    final m = secs ~/ 60;
    final s = secs % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<List<CookingTimerItem>>(
        valueListenable: controller,
        builder: (context, timers, _) {
          if (timers.isEmpty) return const SizedBox.shrink();

          return SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: timers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final t = timers[index];
                final chipBorder = t.isCompleted
                    ? SproutColors.tomato
                    : (t.isRunning ? accentColor.withValues(alpha: 0.65) : borderColor);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: t.isCompleted
                        ? SproutColors.tomato.withValues(alpha: 0.14)
                        : surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: chipBorder, width: 1.2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SproutBouncyTap(
                        onTap: () {
                          SproutHaptics.light();
                          controller.toggleTimer(t.id);
                        },
                        child: Icon(
                          t.isCompleted
                              ? Icons.alarm_on_rounded
                              : (t.isRunning
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded),
                          size: 18,
                          color: t.isCompleted ? SproutColors.tomato : accentColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        t.label,
                        style: TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: primaryTextColor,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        t.isCompleted ? 'Done!' : _fmt(t.remainingSeconds),
                        style: TextStyle(
                          fontFamily: 'Fraunces',
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: t.isCompleted ? SproutColors.tomato : accentColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => controller.removeTimer(t.id),
                        child: Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
