import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/food.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class FoodListCard extends StatefulWidget {
  const FoodListCard({
    required this.food,
    required this.onTap,
    required this.onFavoriteToggle,
    required this.onLikeToggle,
    super.key,
  });

  final Food food;
  final VoidCallback onTap;
  final Future<void> Function() onFavoriteToggle;
  final Future<void> Function() onLikeToggle;

  @override
  State<FoodListCard> createState() => _FoodListCardState();
}

class _FoodListCardState extends State<FoodListCard> {
  late bool _isFavorite;
  late bool _isLiked;
  late int _likes;

  @override
  void initState() {
    super.initState();
    _syncFromFood();
  }

  @override
  void didUpdateWidget(covariant FoodListCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.food.id != widget.food.id) {
      _syncFromFood();
    }
  }

  void _syncFromFood() {
    _isFavorite = widget.food.isFavorite;
    _isLiked = widget.food.isLikedByUser;
    _likes = widget.food.likes;
  }

  Future<void> _handleFavorite() async {
    await widget.onFavoriteToggle();
    if (!mounted) return;
    setState(() => _isFavorite = widget.food.isFavorite);
  }

  Future<void> _handleLike() async {
    await widget.onLikeToggle();
    if (!mounted) return;
    setState(() {
      _isLiked = widget.food.isLikedByUser;
      _likes = widget.food.likes;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final food = widget.food;
    final calText = _formatCalories(food.nutrition.calories);

    return RepaintBoundary(
      child: Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              textDirection: TextDirection.rtl,
              children: [
                _FoodThumbnail(imageUrl: food.listThumbnailUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              food.displayTitle,
                              style: GymTypography.bodyStrong.copyWith(
                                color: t.textPrimary,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.rtl,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$calText کالری',
                            style: GymTypography.metaStrong.copyWith(
                              color: t.inkAccent,
                            ),
                          ),
                        ],
                      ),
                      if (food.meta.foodGroup.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          food.meta.foodGroup,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GymTypography.meta.copyWith(
                            color: t.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      _MacroRow(nutrition: food.nutrition),
                      const SizedBox(height: 8),
                      Row(
                        textDirection: TextDirection.rtl,
                        children: [
                          _InlineAction(
                            icon: LucideIcons.heart,
                            label: _likes > 0
                                ? GymNumbers.digits('$_likes')
                                : null,
                            active: _isLiked,
                            activeColor: t.danger.fg,
                            onTap: _handleLike,
                          ),
                          const SizedBox(width: 12),
                          _InlineAction(
                            icon: _isFavorite
                                ? LucideIcons.bookmark
                                : LucideIcons.bookmarkPlus,
                            active: _isFavorite,
                            activeColor: t.inkAccent,
                            onTap: _handleFavorite,
                          ),
                          const Spacer(),
                          Icon(
                            LucideIcons.chevronLeft,
                            size: 16,
                            color: t.textTertiary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatCalories(String raw) {
    final n = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (n == null) return GymNumbers.digits(raw);
    return GymNumbers.digits(n.round().toString());
  }
}

class _FoodThumbnail extends StatelessWidget {
  const _FoodThumbnail({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;

    return SizedBox(
      width: 64,
      height: 64,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: t.neutralFill,
          child: imageUrl.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.cover,
                  memCacheWidth: 128,
                  memCacheHeight: 128,
                  fadeInDuration: Duration.zero,
                  fadeOutDuration: Duration.zero,
                  placeholder: (_, __) => _placeholderImage(t),
                  errorWidget: (_, __, ___) => _placeholderImage(t),
                )
              : _placeholderImage(t),
        ),
      ),
    );
  }

  Widget _placeholderImage(GymTokens t) {
    return Image.asset(
      Food.placeholderAsset,
      fit: BoxFit.cover,
      cacheWidth: 128,
      cacheHeight: 128,
      errorBuilder: (_, __, ___) => Center(
        child: Icon(
          LucideIcons.utensils,
          color: t.textTertiary,
          size: 22,
        ),
      ),
    );
  }
}

class _MacroRow extends StatelessWidget {
  const _MacroRow({required this.nutrition});

  final FoodNutrition nutrition;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final protein = _parse(nutrition.protein);
    final carbs = _parse(nutrition.carbohydrates);
    final fat = _parse(nutrition.fat);
    final total = protein + carbs + fat;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (total > 0) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 4,
              child: Row(
                children: [
                  Expanded(
                    flex: _flex(protein, total),
                    child: const ColoredBox(color: AppTheme.proteinColor),
                  ),
                  Expanded(
                    flex: _flex(carbs, total),
                    child: const ColoredBox(color: AppTheme.carbsColor),
                  ),
                  Expanded(
                    flex: _flex(fat, total),
                    child: const ColoredBox(color: AppTheme.fatColor),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        Text(
          'پروتئین ${_fmtGram(nutrition.protein)}  •  '
          'کربو ${_fmtGram(nutrition.carbohydrates)}  •  '
          'چربی ${_fmtGram(nutrition.fat)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GymTypography.meta.copyWith(color: t.textSecondary),
        ),
      ],
    );
  }

  static double _parse(String raw) =>
      double.tryParse(raw.trim().replaceAll(',', '.')) ?? 0;

  static int _flex(double part, double total) {
    if (total <= 0) return 1;
    return ((part / total) * 100).round().clamp(1, 100);
  }

  static String _fmtGram(String raw) {
    final n = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (n == null) return GymNumbers.digits('$raw گرم');
    final txt = n % 1 == 0 ? n.toInt().toString() : n.toStringAsFixed(1);
    return GymNumbers.digits('$txt گرم');
  }
}

class _InlineAction extends StatelessWidget {
  const _InlineAction({
    required this.icon,
    required this.active,
    required this.activeColor,
    required this.onTap,
    this.label,
  });

  final IconData icon;
  final String? label;
  final bool active;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final color = active ? activeColor : t.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(
                label!,
                style: GymTypography.meta.copyWith(color: color),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
