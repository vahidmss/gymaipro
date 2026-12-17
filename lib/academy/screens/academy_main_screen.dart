import 'package:flutter/material.dart';
import 'package:gymaipro/academy/models/workout_music.dart';
import 'package:gymaipro/academy/screens/articles_list_screen.dart';
import 'package:gymaipro/academy/screens/legends_list_screen.dart';
import 'package:gymaipro/academy/screens/motivational_videos_screen.dart';
import 'package:gymaipro/academy/screens/music_list_screen.dart';
import 'package:gymaipro/core/web_interaction.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class AcademyMainScreen extends StatefulWidget {
  const AcademyMainScreen({
    super.key,
    this.initialTabIndex,
    this.initialMusicToPlay,
  });

  /// تب اولیه (۰=مقالات، ۱=موزیک، ۲=ویدیو، ۳=اساطیر)
  final int? initialTabIndex;

  /// موزیکی که باید بعد از ورود پخش شود
  final WorkoutMusic? initialMusicToPlay;

  @override
  State<AcademyMainScreen> createState() => _AcademyMainScreenState();
}

class _AcademyMainScreenState extends State<AcademyMainScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  WorkoutMusic? _initialMusicToPlay;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _applyInitialParams(widget.initialTabIndex, widget.initialMusicToPlay);
  }

  @override
  void didUpdateWidget(covariant AcademyMainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex ||
        widget.initialMusicToPlay != oldWidget.initialMusicToPlay) {
      _applyInitialParams(widget.initialTabIndex, widget.initialMusicToPlay);
    }
  }

  void _applyInitialParams(int? tabIndex, WorkoutMusic? music) {
    if (music != null) _initialMusicToPlay = music;
    if (tabIndex != null && tabIndex >= 0 && tabIndex < 4) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabController.index != tabIndex) {
          _tabController.animateTo(tabIndex);
        }
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          systemOverlayStyle: context.systemOverlayStyle,
          backgroundColor: t.bg,
          foregroundColor: t.textPrimary,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'بازگشت',
            icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(
            'آکادمی',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          centerTitle: true,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(46),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: t.borderSubtle),
                  bottom: BorderSide(color: t.borderSubtle),
                ),
              ),
              child: TabBar(
                controller: _tabController,
                indicatorColor: t.accent,
                indicatorWeight: 2,
                indicatorSize: TabBarIndicatorSize.label,
                dividerColor: Colors.transparent,
                labelColor: t.inkAccent,
                unselectedLabelColor: t.textSecondary,
                labelStyle: GymTypography.metaStrong,
                unselectedLabelStyle: GymTypography.meta,
                tabAlignment: TabAlignment.fill,
                tabs: const [
                  Tab(height: 44, text: 'مقالات'),
                  Tab(height: 44, text: 'موزیک'),
                  Tab(height: 44, text: 'ویدیو'),
                  Tab(height: 44, text: 'اساطیر'),
                ],
              ),
            ),
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          physics: WebInteraction.tabBarViewPhysics,
          children: [
            const ArticlesListScreen(),
            MusicListScreen(initialMusicToPlay: _initialMusicToPlay),
            const MotivationalVideosScreen(),
            const LegendsListScreen(),
          ],
        ),
      ),
    );
  }
}
