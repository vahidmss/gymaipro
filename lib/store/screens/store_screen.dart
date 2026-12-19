import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_motion.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/store/models/store_product.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// صفحهٔ فروشگاه جیم‌ای‌آی — ویترین تحریریه با نظم ۳سایزی، بدون برچسب تزیینی روی تصاویر و با هویت یکپارچه.
class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  StoreCategory? _selectedCategory;

  List<StoreProduct> get _filtered {
    if (_selectedCategory == null) return StoreProduct.samples;
    return StoreProduct.samples
        .where((p) => p.category == _selectedCategory)
        .toList();
  }

  void _notifyMe() {
    final t = context.tokens;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: t.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: t.accentBorder),
          ),
          content: Row(
            textDirection: TextDirection.rtl,
            children: [
              Icon(LucideIcons.bellRing, size: 18, color: t.inkAccent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'فروشگاه در حال آماده‌سازی است؛ به محض شروع فروش از طریق اعلان‌ها اطلاع‌رسانی می‌شود.',
                  style: GymTypography.meta.copyWith(color: t.textPrimary),
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              systemOverlayStyle: context.systemOverlayStyle,
              backgroundColor: t.bg,
              foregroundColor: t.textPrimary,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              pinned: true,
              centerTitle: true,
              leading: IconButton(
                icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: Text(
                'فروشگاه جیم‌ای‌آی',
                style: GymTypography.heading.copyWith(color: t.textPrimary),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, thickness: 1, color: t.borderSubtle),
              ),
            ),

            // Editorial Hero — full-bleed darkroom product photography + RTL negative space.
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Container(
                  height: 224,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0B0E),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: t.isDark
                          ? const Color(0x4DF2B738)
                          : const Color(0x59C79221),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: t.isDark ? 0.36 : 0.14,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        'images/store_hero_v2.jpg',
                        fit: BoxFit.cover,
                        alignment: Alignment.centerLeft,
                        filterQuality: FilterQuality.high,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: Color(0xFF0A0B0E)),
                      ),
                      const IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                              colors: [
                                Color(0xFA0A0B0E),
                                Color(0xE80A0B0E),
                                Color(0x520A0B0E),
                                Color(0x000A0B0E),
                              ],
                              stops: [0.0, 0.44, 0.68, 0.85],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(18),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: 0.66,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'فروشگاه تخصصی جیم‌آی',
                                  style: GymTypography.metaStrong.copyWith(
                                    fontSize: 12,
                                    color: const Color(0xFFF5C249),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'مکمل‌ها و تجهیزات منتخب مربیان',
                                  style: GymTypography.heading.copyWith(
                                    fontSize: 20,
                                    height: 1.25,
                                    color: const Color(0xFFF5F4EF),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'مکمل‌های اصل و ابزار تمرین با ارسال مستقیم، به‌زودی در دسترس اعضا.',
                                  style: GymTypography.meta.copyWith(
                                    color: const Color(0xFFC9C7BE),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  height: 42,
                                  child: FilledButton.icon(
                                    onPressed: _notifyMe,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFFF2B738),
                                      foregroundColor: const Color(0xFF0A0906),
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      textStyle: GymTypography.metaStrong,
                                    ),
                                    icon: const Icon(LucideIcons.bell, size: 16),
                                    label: const Text('اطلاع از شروع فروش'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Connected Category Tab Strip (flat hairline, 13px bold)
            SliverToBoxAdapter(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: t.bg,
                  border: Border(
                    top: BorderSide(color: t.borderSubtle),
                    bottom: BorderSide(color: t.borderSubtle),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    textDirection: TextDirection.rtl,
                    children: [
                      _CategoryTab(
                        label: 'همه',
                        selected: _selectedCategory == null,
                        onTap: () => setState(() => _selectedCategory = null),
                      ),
                      for (final category in StoreCategory.values)
                        _CategoryTab(
                          label: category.label,
                          selected: _selectedCategory == category,
                          onTap: () =>
                              setState(() => _selectedCategory = category),
                        ),
                    ],
                  ),
                ),
              ),
            ),

            // Clean 2-Column Editorial Grid (3 body sizes: 18 / 15 / 13, zero overlaid pills)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
              sliver: SliverLayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.crossAxisExtent >= 760
                      ? 3
                      : 2;
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.72,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _ProductTile(
                        product: _filtered[index],
                        onTap: () => _openProductSheet(_filtered[index]),
                      ),
                      childCount: _filtered.length,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openProductSheet(StoreProduct product) {
    final t = context.tokens;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: t.border),
      ),
      builder: (ctx) {
        final st = ctx.tokens;
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: st.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  product.title,
                  style: GymTypography.heading.copyWith(color: st.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  '${product.partner} · ${product.category.label} · امتیاز ${product.ratingLabel}',
                  style: GymTypography.meta.tabular.copyWith(
                    color: st.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${product.subtitle}. ${product.highlight}.',
                  style: GymTypography.body.copyWith(color: st.textSecondary),
                ),
                const SizedBox(height: 14),
                Row(
                  textDirection: TextDirection.rtl,
                  children: [
                    Text(
                      product.priceLabel,
                      style: GymTypography.heading.tabular.copyWith(
                        color: st.inkAccent,
                      ),
                    ),
                    if (product.originalPriceLabel != null) ...[
                      const SizedBox(width: 10),
                      Text(
                        product.originalPriceLabel!,
                        style: GymTypography.meta.tabular.copyWith(
                          color: st.textTertiary,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _notifyMe();
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: st.accent,
                      foregroundColor: st.onAccent,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      textStyle: GymTypography.control,
                    ),
                    child: const Text('اطلاع از موجود شدن'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CategoryTab extends StatelessWidget {
  const _CategoryTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final dur = GymMotion.durationOf(context, GymMotion.interactive);

    return InkWell(
      onTap: onTap,
      child: AnimatedContainer(
        duration: dur,
        curve: GymMotion.curveOf(context),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? t.accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: (selected ? GymTypography.metaStrong : GymTypography.meta)
              .copyWith(color: selected ? t.inkAccent : t.textSecondary),
        ),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product, required this.onTap});

  final StoreProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean unobstructed visual frame — zero corner badges/pills!
              Expanded(
                child: ColoredBox(
                  color: t.neutralFill,
                  child: Center(
                    child: Icon(
                      product.icon,
                      size: 40,
                      color: t.inkAccent,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.bodyStrong.copyWith(
                        color: t.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${product.partner} · به‌زودی',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.meta.copyWith(
                        color: t.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      product.priceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GymTypography.metaStrong.tabular.copyWith(
                        color: t.inkAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
