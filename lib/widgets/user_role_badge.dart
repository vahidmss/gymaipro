import 'package:flutter/material.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class UserRoleBadge extends StatelessWidget {
  const new({
    required this.role,
    super.key,
    this.fontSize,
    this.padding,
    this.showIcon = true,
  });

  final String role;
  final double? fontSize;
  final EdgeInsets? padding;
  final bool showIcon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final roleInfo = _getRoleInfo(role, t);
    final resolvedSize = (fontSize != null && fontSize! >= 12)
        ? fontSize!
        : 12.0;

    return Container(
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: roleInfo.backgroundColor,
        borderRadius: GymRadius.pill,
        border: Border.all(color: roleInfo.borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showIcon) ...<Widget>[
            Icon(roleInfo.icon, color: roleInfo.color, size: resolvedSize + 2),
            const SizedBox(width: 4),
          ],
          Text(
            roleInfo.label,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: roleInfo.color,
              fontSize: resolvedSize,
              fontWeight: GymWeights.bold,
              height: 1.3,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }

  RoleInfo _getRoleInfo(String role, GymTokens t) {
    switch (role.toLowerCase()) {
      case 'trainer':
        return RoleInfo(
          label: 'مربی',
          color: t.violet.fg,
          backgroundColor: t.violet.bg,
          borderColor: t.violet.border,
          icon: LucideIcons.userCheck,
        );
      case 'admin':
        return RoleInfo(
          label: 'ادمین',
          color: t.danger.fg,
          backgroundColor: t.danger.bg,
          borderColor: t.danger.border,
          icon: LucideIcons.shield,
        );
      case 'athlete':
      default:
        return RoleInfo(
          label: 'کاربر',
          color: t.success.fg,
          backgroundColor: t.success.bg,
          borderColor: t.success.border,
          icon: LucideIcons.user,
        );
    }
  }
}

class RoleInfo {
  new({
    required this.label,
    required this.color,
    required this.icon,
    Color? backgroundColor,
    Color? borderColor,
  }) : backgroundColor = backgroundColor ?? color.withValues(alpha: 0.14),
       borderColor = borderColor ?? color.withValues(alpha: 0.3);

  final String label;
  final Color color;
  final Color backgroundColor;
  final Color borderColor;
  final IconData icon;
}
