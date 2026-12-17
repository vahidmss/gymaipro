import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/features/coach/presentation/widgets/coach_presence_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// One action in the coach orbital command stage.
class CoachOrbitAction {
  const CoachOrbitAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    this.locked = false,
    this.lockedHint,
  });

  final String id;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool locked;
  final String? lockedHint;
}

/// استیج فرماندهی مربی هوشمند: پس‌زمینه دارک‌روم استودیویی + هسته زنده کرنومتری طلایی + اکشن‌های مداری.
class CoachOrbitMenu extends StatelessWidget {
  const CoachOrbitMenu({
    required this.actions,
    this.coreSize = 128,
    this.orbitRadius = 110,
    super.key,
  });

  final List<CoachOrbitAction> actions;
  final double coreSize;
  final double orbitRadius;

  static const _stageBackdrop = 'images/ai_coach_stage_v2.jpg';
  static const _goldAccent = Color(0xFFF2B738);
  static const _goldInk = Color(0xFFF5C249);
  static const _heroWhite = Color(0xFFF5F4EF);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final items = actions.take(4).toList();
    if (items.isEmpty) return const SizedBox.shrink();

    final stageBorder = t.isDark
        ? const Color(0x4DF2B738)
        : const Color(0x5CC79221);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF08090B),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: stageBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: t.isDark ? 0.42 : 0.16),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // پس‌زمینه استیج دارک‌روم با نور طلایی متمرکز روی هسته
          Positioned.fill(
            child: Image.asset(
              _stageBackdrop,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              filterQuality: FilterQuality.high,
              errorBuilder: (_, _, _) =>
                  const ColoredBox(color: Color(0xFF08090B)),
            ),
          ),

          // سایه‌پردازی کنترل‌شده پایین استیج برای خوانایی ۱۰۰٪ اکشن‌ها
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x2608090B),
                      Color(0x5208090B),
                      Color(0xEB08090B),
                    ],
                    stops: [0.0, 0.56, 1.0],
                  ),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // برچسب زنده بالای استیج
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  textDirection: TextDirection.rtl,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: _goldAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'هسته هوشمند مربیگری',
                      style: GymTypography.metaStrong.copyWith(
                        fontSize: 12,
                        color: _goldInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // هسته زنده کرنومتری طلایی وسط نور صحنه
                CoachPresenceCore(
                  size: coreSize.clamp(116.0, 136.0),
                  onDarkStage: true,
                ),
                const SizedBox(height: 18),

                // پادهای اکشن مداری با شیشه تیره کربنی و حاشیه طلایی ظریف
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _OrbitalPod(
                          action: items[i],
                          heroWhite: _heroWhite,
                          goldInk: _goldInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbitalPod extends StatelessWidget {
  const _OrbitalPod({
    required this.action,
    required this.heroWhite,
    required this.goldInk,
  });

  final CoachOrbitAction action;
  final Color heroWhite;
  final Color goldInk;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xD912151C),
      borderRadius: BorderRadius.circular(15),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          action.onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: action.locked
                  ? const Color(0x28FFFFFF)
                  : const Color(0x47F2B738),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: action.locked
                          ? const Color(0x18FFFFFF)
                          : const Color(0x26F2B738),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: action.locked
                            ? const Color(0x26FFFFFF)
                            : const Color(0x52F2B738),
                      ),
                    ),
                    child: Icon(
                      action.icon,
                      size: 19,
                      color: action.locked ? const Color(0xFF828791) : goldInk,
                    ),
                  ),
                  if (action.locked)
                    Positioned(
                      right: -3,
                      top: -3,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF1A1D24),
                          border: Border.all(color: const Color(0x40FFFFFF)),
                        ),
                        child: const Icon(
                          LucideIcons.lock,
                          size: 9,
                          color: Color(0xFFA4A8B0),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                action.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GymTypography.metaStrong.copyWith(
                  fontSize: 12,
                  color: action.locked ? const Color(0xFFA4A8B0) : heroWhite,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
