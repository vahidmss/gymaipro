import 'package:flutter/material.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_console_tokens.dart';
import 'package:gymaipro/trainer_dashboard/console/trainer_module_hero.dart';
import 'package:gymaipro/trainer_dashboard/screens/custom_exercises_tab.dart';
import 'package:gymaipro/trainer_dashboard/screens/custom_musics_tab.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_templates_tab.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Unified Trainer Content Studio: Reusable Templates + Custom Exercises + Custom Music.
class TrainerContentTab extends StatefulWidget {
  const TrainerContentTab({super.key});

  @override
  State<TrainerContentTab> createState() => _TrainerContentTabState();
}

class _TrainerContentTabState extends State<TrainerContentTab> {
  int _segment = 0; // 0 = templates, 1 = exercises, 2 = music
  final Set<int> _mountedSegments = <int>{0};

  void _selectSegment(int next) {
    if (_segment == next) return;
    setState(() {
      _segment = next;
      _mountedSegments.add(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width >= 1100 ? 24.0 : 14.0;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(horizontal, 12, horizontal, 8),
          child: Column(
            children: [
              const TrainerModuleHero(
                title: 'استودیو محتوا و بانک قالب‌ها',
                subtitle:
                    'قالب‌های آماده برنامه، حرکات اختصاصی و پلی‌لیست‌های مربیگری شما',
                icon: LucideIcons.library,
              ),
              const SizedBox(height: 10),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: p.border),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SegmentChip(
                          label: 'قالب‌ها',
                          icon: LucideIcons.copyCheck,
                          selected: _segment == 0,
                          onTap: () => _selectSegment(0),
                        ),
                      ),
                      Expanded(
                        child: _SegmentChip(
                          label: 'حرکات من',
                          icon: LucideIcons.dumbbell,
                          selected: _segment == 1,
                          onTap: () => _selectSegment(1),
                        ),
                      ),
                      Expanded(
                        child: _SegmentChip(
                          label: 'موزیک‌ها',
                          icon: LucideIcons.music,
                          selected: _segment == 2,
                          onTap: () => _selectSegment(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _segment,
            children: [
              _mountedSegments.contains(0)
                  ? const TrainerTemplatesTab()
                  : const SizedBox.shrink(),
              _mountedSegments.contains(1)
                  ? const CustomExercisesTab()
                  : const SizedBox.shrink(),
              _mountedSegments.contains(2)
                  ? const CustomMusicsTab()
                  : const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }
}

class _SegmentChip extends StatelessWidget {
  const _SegmentChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = TrainerConsolePalette.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? p.accentSoft : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? p.accentBorder : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? p.accent : p.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? p.accent : p.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
