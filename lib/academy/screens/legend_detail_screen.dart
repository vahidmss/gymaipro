import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/academy/models/fitness_legend.dart';
import 'package:gymaipro/academy/widgets/article_content.dart';
import 'package:gymaipro/academy/widgets/article_image.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shamsi_date/shamsi_date.dart';

class LegendDetailScreen extends StatefulWidget {
  const LegendDetailScreen({required this.legend, super.key});
  final FitnessLegend legend;

  @override
  State<LegendDetailScreen> createState() => _LegendDetailScreenState();
}

class _LegendDetailScreenState extends State<LegendDetailScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: AppBar(
        backgroundColor: context.backgroundColor,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'بازگشت',
          icon: Icon(LucideIcons.arrowRight, color: context.textColor),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'جزئیات اسطوره',
          style: context.headingStyle.copyWith(
            fontSize: 18.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: 28.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.legend.featuredImageUrl != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16.r),
                  child: ArticleImage(
                    imageUrl: widget.legend.featuredImageUrl!,
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.legend.fullName,
                    style: context.headingStyle.copyWith(
                      fontSize: 22.sp,
                      fontWeight: FontWeight.w900,
                      height: 1.3,
                    ),
                  ),
                  if (widget.legend.nickname != null) ...[
                    SizedBox(height: 6.h),
                    Text(
                      widget.legend.nickname!,
                      style: context.bodyStyle.copyWith(
                        fontSize: 15.sp,
                        color: AppTheme.goldColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  SizedBox(height: 10.h),
                  Text(
                    [
                      if (widget.legend.nationality != null)
                        widget.legend.nationality!,
                      if (widget.legend.olympiaTitles != null)
                        '${widget.legend.olympiaTitles} قهرمانی مستر المپیا',
                      if (widget.legend.heightCm != null)
                        'قد ${widget.legend.heightCm} سانتی‌متر',
                      if (widget.legend.weightStage != null)
                        'وزن ${widget.legend.weightStage} کیلوگرم',
                      _formatJalali(widget.legend.date),
                    ].join(' · '),
                    style: context.bodyStyle.copyWith(
                      fontSize: 13,
                      height: 1.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: context.textSecondary,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Divider(
                      height: 1,
                      thickness: 1,
                      color: context.separatorColor,
                    ),
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 660),
                    child: ArticleContent(
                      contentHtml: widget.legend.contentHtml,
                      stripDuplicateTitle: widget.legend.fullName,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatJalali(DateTime dt) {
    final j = Jalali.fromDateTime(dt);
    final f = j.formatter;
    return '${j.day} ${f.mN} ${j.year}';
  }
}
