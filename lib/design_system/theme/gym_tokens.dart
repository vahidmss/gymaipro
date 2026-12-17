import 'package:flutter/material.dart';

/// Semantic tone triplet (foreground, soft background, subtle border).
@immutable
class GymTone {
  const new({
    required this.fg,
    required this.bg,
    required this.border,
  });

  factory lerp(GymTone a, GymTone b, double t) {
    return GymTone(
      fg: Color.lerp(a.fg, b.fg, t)!,
      bg: Color.lerp(a.bg, b.bg, t)!,
      border: Color.lerp(a.border, b.border, t)!,
    );
  }

  final Color fg;
  final Color bg;
  final Color border;

  GymTone copyWith({
    Color? fg,
    Color? bg,
    Color? border,
  }) {
    return GymTone(
      fg: fg ?? this.fg,
      bg: bg ?? this.bg,
      border: border ?? this.border,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GymTone &&
        other.fg == fg &&
        other.bg == bg &&
        other.border == border;
  }

  @override
  int get hashCode => Object.hash(fg, bg, border);
}

/// Single-source-of-truth athletic visual tokens for GymAI Pro
/// ("Iron Obsidian & Championship Gold").
@immutable
class GymTokens extends ThemeExtension<GymTokens> {
  const new({
    required this.isDark,
    required this.bg,
    required this.bgDeep,
    required this.surface,
    required this.surfaceElevated,
    required this.chrome,
    required this.neutralFill,
    required this.heroSurface,
    required this.onHero,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.textDisabled,
    required this.accentFill,
    required this.accentStrong,
    required this.accentSoft,
    required this.accentBorder,
    required this.onAccent,
    required this.inkAccent,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
    required this.violet,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.skeletonBase,
    required this.skeletonHighlight,
  });

  /// Light mode palette ("Warm Chalk & Championship Gold").
  /// WCAG 2.1 verified:
  /// - `onAccent` `#111317` on `accentFill` `#F2B738`: 10.28:1 (AAA)
  /// - `inkAccent` `#8C5A00` on `#FFFFFF` / `#F6F5F1`: 5.87:1 / 5.38:1 (AA)
  /// - `textPrimary` `#111317` on `#FFFFFF`: 18.59:1 (AAA)
  static const GymTokens light = GymTokens(
    isDark: false,
    bg: Color(0xFFF6F5F1),
    bgDeep: Color(0xFFECEAE2),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFFFFFFF),
    chrome: Color(0xFFFAF9F6),
    neutralFill: Color(0xFFEFECE4),
    heroSurface: Color(0xFF111317),
    onHero: Color(0xFFF5F4EF),
    border: Color(0xFFDDD9CE),
    borderSubtle: Color(0xFFEAE7DE),
    textPrimary: Color(0xFF111317),
    textSecondary: Color(0xFF4B5059),
    textTertiary: Color(0xFF606670),
    textDisabled: Color(0xFF8C9099),
    accentFill: Color(0xFFF2B738),
    accentStrong: Color(0xFFE5A726),
    accentSoft: Color(0xFFFBF3DF),
    accentBorder: Color(0xFFD6A12C),
    onAccent: Color(0xFF111317),
    inkAccent: Color(0xFF8C5A00),
    success: GymTone(
      fg: Color(0xFF15803D),
      bg: Color(0xFFEAF7EF),
      border: Color(0xFFB7E4C7),
    ),
    warning: GymTone(
      fg: Color(0xFFB45309),
      bg: Color(0xFFFEF4E6),
      border: Color(0xFFF6D29B),
    ),
    danger: GymTone(
      fg: Color(0xFFC62828),
      bg: Color(0xFFFDECEC),
      border: Color(0xFFF5B7B7),
    ),
    info: GymTone(
      fg: Color(0xFF1D4ED8),
      bg: Color(0xFFEAF1FE),
      border: Color(0xFFB8D0FA),
    ),
    violet: GymTone(
      fg: Color(0xFF8C5A00),
      bg: Color(0xFFFBF3DF),
      border: Color(0xFFD6A12C),
    ),
    protein: Color(0xFF15803D),
    carbs: Color(0xFF1D4ED8),
    fat: Color(0xFFC2410C),
    skeletonBase: Color(0xFFEAE7DE),
    skeletonHighlight: Color(0xFFF6F5F1),
  );

  /// Dark mode palette ("Iron Obsidian & Championship Gold").
  /// WCAG 2.1 verified:
  /// - `onAccent` `#0A0906` on `accentFill` `#F2B738`: 11.00:1 (AAA)
  /// - `inkAccent` `#F5C249` on `#08090B`: 11.15:1 (AAA)
  /// - `textPrimary` `#F5F4EF` on `#08090B`: 18.09:1 (AAA)
  static const GymTokens dark = GymTokens(
    isDark: true,
    bg: Color(0xFF08090B),
    bgDeep: Color(0xFF040506),
    surface: Color(0xFF121418),
    surfaceElevated: Color(0xFF1A1D24),
    chrome: Color(0xFF0C0E12),
    neutralFill: Color(0xFF181B22),
    heroSurface: Color(0xFF121418),
    onHero: Color(0xFFF5F4EF),
    border: Color(0xFF262A34),
    borderSubtle: Color(0xFF1C1F27),
    textPrimary: Color(0xFFF5F4EF),
    textSecondary: Color(0xFFA4A8B0),
    textTertiary: Color(0xFF828791),
    textDisabled: Color(0xFF5A5F69),
    accentFill: Color(0xFFF2B738),
    accentStrong: Color(0xFFFFD05A),
    accentSoft: Color(0xFF271E0B),
    accentBorder: Color(0xFF5C4415),
    onAccent: Color(0xFF0A0906),
    inkAccent: Color(0xFFF5C249),
    success: GymTone(
      fg: Color(0xFF34D399),
      bg: Color(0xFF0E261C),
      border: Color(0xFF1C4B36),
    ),
    warning: GymTone(
      fg: Color(0xFFFBBF24),
      bg: Color(0xFF2B210B),
      border: Color(0xFF523E14),
    ),
    danger: GymTone(
      fg: Color(0xFFF87171),
      bg: Color(0xFF2C1215),
      border: Color(0xFF572329),
    ),
    info: GymTone(
      fg: Color(0xFF60A5FA),
      bg: Color(0xFF10203A),
      border: Color(0xFF1F3B66),
    ),
    violet: GymTone(
      fg: Color(0xFFF5C249),
      bg: Color(0xFF271E0B),
      border: Color(0xFF5C4415),
    ),
    protein: Color(0xFF34D399),
    carbs: Color(0xFF60A5FA),
    fat: Color(0xFFFB923C),
    skeletonBase: Color(0xFF181B22),
    skeletonHighlight: Color(0xFF262A34),
  );

  final bool isDark;
  final Color bg;
  final Color bgDeep;
  final Color surface;
  final Color surfaceElevated;
  final Color chrome;
  final Color neutralFill;
  final Color heroSurface;
  final Color onHero;
  final Color border;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color textDisabled;
  final Color accentFill;
  final Color accentStrong;
  final Color accentSoft;
  final Color accentBorder;
  final Color onAccent;
  final Color inkAccent;
  final GymTone success;
  final GymTone warning;
  final GymTone danger;
  final GymTone info;
  final GymTone violet;
  final Color protein;
  final Color carbs;
  final Color fat;
  final Color skeletonBase;
  final Color skeletonHighlight;

  /// Primary interactive accent fill (alias of [accentFill]).
  Color get accent => accentFill;

  /// Brand tone triplet derived from accent tokens.
  GymTone get brand => GymTone(
    fg: inkAccent,
    bg: accentSoft,
    border: accentBorder,
  );

  /// Neutral tone triplet derived from surface/text/border tokens.
  GymTone get neutral => GymTone(
    fg: textSecondary,
    bg: neutralFill,
    border: border,
  );

  /// Resolves [GymTokens] from [ThemeData], safely falling back by brightness
  /// when the extension is not registered (e.g. plain `MaterialApp()` in tests).
  static GymTokens of(BuildContext context) {
    final theme = Theme.of(context);
    final ext = theme.extension<GymTokens>();
    if (ext != null) return ext;
    return theme.brightness == Brightness.dark ? dark : light;
  }

  @override
  GymTokens copyWith({
    bool? isDark,
    Color? bg,
    Color? bgDeep,
    Color? surface,
    Color? surfaceElevated,
    Color? chrome,
    Color? neutralFill,
    Color? heroSurface,
    Color? onHero,
    Color? border,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
    Color? textDisabled,
    Color? accentFill,
    Color? accentStrong,
    Color? accentSoft,
    Color? accentBorder,
    Color? onAccent,
    Color? inkAccent,
    GymTone? success,
    GymTone? warning,
    GymTone? danger,
    GymTone? info,
    GymTone? violet,
    Color? protein,
    Color? carbs,
    Color? fat,
    Color? skeletonBase,
    Color? skeletonHighlight,
  }) {
    return GymTokens(
      isDark: isDark ?? this.isDark,
      bg: bg ?? this.bg,
      bgDeep: bgDeep ?? this.bgDeep,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      chrome: chrome ?? this.chrome,
      neutralFill: neutralFill ?? this.neutralFill,
      heroSurface: heroSurface ?? this.heroSurface,
      onHero: onHero ?? this.onHero,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
      textDisabled: textDisabled ?? this.textDisabled,
      accentFill: accentFill ?? this.accentFill,
      accentStrong: accentStrong ?? this.accentStrong,
      accentSoft: accentSoft ?? this.accentSoft,
      accentBorder: accentBorder ?? this.accentBorder,
      onAccent: onAccent ?? this.onAccent,
      inkAccent: inkAccent ?? this.inkAccent,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      violet: violet ?? this.violet,
      protein: protein ?? this.protein,
      carbs: carbs ?? this.carbs,
      fat: fat ?? this.fat,
      skeletonBase: skeletonBase ?? this.skeletonBase,
      skeletonHighlight: skeletonHighlight ?? this.skeletonHighlight,
    );
  }

  @override
  GymTokens lerp(ThemeExtension<GymTokens>? other, double t) {
    if (other is! GymTokens) return this;
    return GymTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: Color.lerp(bg, other.bg, t)!,
      bgDeep: Color.lerp(bgDeep, other.bgDeep, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      chrome: Color.lerp(chrome, other.chrome, t)!,
      neutralFill: Color.lerp(neutralFill, other.neutralFill, t)!,
      heroSurface: Color.lerp(heroSurface, other.heroSurface, t)!,
      onHero: Color.lerp(onHero, other.onHero, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      accentFill: Color.lerp(accentFill, other.accentFill, t)!,
      accentStrong: Color.lerp(accentStrong, other.accentStrong, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentBorder: Color.lerp(accentBorder, other.accentBorder, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      inkAccent: Color.lerp(inkAccent, other.inkAccent, t)!,
      success: GymTone.lerp(success, other.success, t),
      warning: GymTone.lerp(warning, other.warning, t),
      danger: GymTone.lerp(danger, other.danger, t),
      info: GymTone.lerp(info, other.info, t),
      violet: GymTone.lerp(violet, other.violet, t),
      protein: Color.lerp(protein, other.protein, t)!,
      carbs: Color.lerp(carbs, other.carbs, t)!,
      fat: Color.lerp(fat, other.fat, t)!,
      skeletonBase: Color.lerp(skeletonBase, other.skeletonBase, t)!,
      skeletonHighlight: Color.lerp(
        skeletonHighlight,
        other.skeletonHighlight,
        t,
      )!,
    );
  }
}

/// Concise BuildContext access to [GymTokens].
extension GymTokensContext on BuildContext {
  GymTokens get tokens => GymTokens.of(this);
}
