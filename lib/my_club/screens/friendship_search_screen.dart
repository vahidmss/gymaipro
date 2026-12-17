import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gymaipro/core/errors/gym_error_copy.dart';
import 'package:gymaipro/design_system/theme/gym_numbers.dart';
import 'package:gymaipro/design_system/theme/gym_radius.dart';
import 'package:gymaipro/design_system/theme/gym_tokens.dart';
import 'package:gymaipro/design_system/theme/gym_typography.dart';
import 'package:gymaipro/models/friendship_models.dart';
import 'package:gymaipro/my_club/services/friendship_service.dart';
import 'package:gymaipro/theme/app_theme.dart';
import 'package:gymaipro/utils/safe_set_state.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// جستجوی دوستان — الگوی اپ‌های حرفه‌ای:
/// فقط با نام کاربری شناخته‌شده، حداقل ۳ کاراکتر، debounce، بدون لیست کشف کاربران.
class FriendshipSearchScreen extends StatefulWidget {
  const FriendshipSearchScreen({super.key});

  @override
  State<FriendshipSearchScreen> createState() => _FriendshipSearchScreenState();
}

class _FriendshipSearchScreenState extends State<FriendshipSearchScreen> {
  static const _debounceMs = 350;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  List<UserProfile> _searchResults = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _activeQuery;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String raw) {
    final query = raw.trim();
    _debounce?.cancel();

    if (query.length < FriendshipService.searchMinLength) {
      SafeSetState.call(this, () {
        _searchResults = [];
        _hasSearched = false;
        _isLoading = false;
        _activeQuery = null;
      });
      return;
    }

    SafeSetState.call(this, () => _isLoading = true);
    _debounce = Timer(const Duration(milliseconds: _debounceMs), () {
      unawaited(_searchUsers(query));
    });
  }

  Future<void> _searchUsers(String query) async {
    if (!mounted) return;
    if (query.trim().length < FriendshipService.searchMinLength) return;

    _activeQuery = query;
    SafeSetState.call(this, () => _isLoading = true);

    try {
      final users = await FriendshipService.searchUsers(query);
      if (!mounted || _activeQuery != query) return;
      SafeSetState.call(this, () {
        _searchResults = users;
        _hasSearched = true;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || _activeQuery != query) return;
      SafeSetState.call(this, () => _isLoading = false);
      final t = context.tokens;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            GymErrorCopy.from(e),
            style: GymTypography.meta.copyWith(color: Colors.white),
          ),
          backgroundColor: t.danger.fg,
        ),
      );
    }
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    SafeSetState.call(this, () {
      _searchResults = [];
      _hasSearched = false;
      _isLoading = false;
      _activeQuery = null;
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final typed = _searchController.text.trim();
    final needsMoreChars =
        typed.isNotEmpty && typed.length < FriendshipService.searchMinLength;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: t.bg,
        appBar: AppBar(
          backgroundColor: t.chrome,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(
            'جستجوی دوستان',
            style: GymTypography.heading.copyWith(color: t.textPrimary),
          ),
          centerTitle: true,
          leading: IconButton(
            icon: Icon(LucideIcons.arrowRight, color: t.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 12.h),
              child: TextField(
                controller: _searchController,
                focusNode: _focusNode,
                onChanged: _onQueryChanged,
                textInputAction: TextInputAction.search,
                style: GymTypography.body.copyWith(color: t.textPrimary),
                decoration: InputDecoration(
                  hintText: 'نام کاربری را وارد کنید...',
                  hintStyle: GymTypography.body.copyWith(color: t.textTertiary),
                  prefixIcon: Icon(LucideIcons.search, color: t.inkAccent),
                  suffixIcon: typed.isNotEmpty
                      ? IconButton(
                          icon: Icon(
                            LucideIcons.x,
                            color: t.textSecondary,
                            size: 18,
                          ),
                          onPressed: _clearSearch,
                        )
                      : null,
                  filled: true,
                  fillColor: t.surface,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14.w,
                    vertical: 14.h,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: GymRadius.radiusMd,
                    borderSide: BorderSide(color: t.borderSubtle),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: GymRadius.radiusMd,
                    borderSide: BorderSide(color: t.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: GymRadius.radiusMd,
                    borderSide: BorderSide(color: t.accent, width: 1.5),
                  ),
                  helperText: needsMoreChars
                      ? 'حداقل ${GymNumbers.integer(FriendshipService.searchMinLength)} کاراکتر وارد کنید'
                      : null,
                  helperStyle: GymTypography.meta
                      .copyWith(color: t.inkAccent)
                      .tabular,
                ),
              ),
            ),
            Expanded(child: _buildContent(needsMoreChars: needsMoreChars)),
          ],
        ),
      ),
    );
  }

  Widget _buildContent({required bool needsMoreChars}) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.goldColor),
      );
    }

    if (_hasSearched) {
      return _buildSearchResults();
    }

    return _buildIdleHint(needsMoreChars: needsMoreChars);
  }

  Widget _buildIdleHint({required bool needsMoreChars}) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80.w,
              height: 80.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.goldColor.withValues(alpha: 0.12),
                border: Border.all(
                  color: AppTheme.goldColor.withValues(alpha: 0.3),
                ),
              ),
              child: Icon(
                LucideIcons.search,
                size: 34.sp,
                color: AppTheme.goldColor,
              ),
            ),
            SizedBox(height: 20.h),
            Text(
              needsMoreChars
                  ? 'ادامه بدهید...'
                  : 'دوست‌تان را با نام کاربری پیدا کنید',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w700,
                color: context.textColor,
                fontFamily: AppTheme.fontFamily,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 8.h),
            Text(
              'برای حفظ حریم خصوصی، جستجو فقط با حداقل '
              '${FriendshipService.searchMinLength} کاراکتر از نام کاربری انجام می‌شود.',
              style: TextStyle(
                fontSize: 13.sp,
                color: context.textSecondary,
                fontFamily: AppTheme.fontFamily,
                height: 1.55,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 32.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                LucideIcons.searchX,
                size: 52.sp,
                color: context.textSecondary.withValues(alpha: 0.5),
              ),
              SizedBox(height: 16.h),
              Text(
                'نتیجه‌ای یافت نشد',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: context.textColor,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                'نام کاربری را دقیق‌تر وارد کنید',
                style: TextStyle(
                  color: context.textSecondary,
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13.sp,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 24.h),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final user = _searchResults[index];
        return _UserCard(
          user: user,
          onViewProfile: () => _viewProfile(user),
        );
      },
    );
  }

  void _viewProfile(UserProfile user) {
    Navigator.pushNamed(context, '/user-profile', arguments: user.id);
  }
}

class _UserCard extends StatefulWidget {
  const _UserCard({
    required this.user,
    required this.onViewProfile,
  });
  final UserProfile user;
  final VoidCallback onViewProfile;

  @override
  State<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends State<_UserCard> {
  FriendshipStatus _friendshipStatus = FriendshipStatus.none;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkFriendshipStatus();
  }

  @override
  void didUpdateWidget(covariant _UserCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.id != widget.user.id) {
      _isLoading = true;
      _checkFriendshipStatus();
    }
  }

  Future<void> _checkFriendshipStatus() async {
    try {
      final status = await FriendshipService.getFriendshipStatus(
        widget.user.id,
      );
      SafeSetState.call(this, () {
        _friendshipStatus = status;
        _isLoading = false;
      });
    } catch (_) {
      SafeSetState.call(this, () => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: GymRadius.radiusMd,
          side: BorderSide(color: t.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onViewProfile,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            child: Row(
              children: [
                Stack(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: t.accentSoft,
                      backgroundImage: widget.user.avatarUrl != null
                          ? NetworkImage(widget.user.avatarUrl!)
                          : null,
                      child: widget.user.avatarUrl == null
                          ? Icon(
                              LucideIcons.user,
                              color: t.inkAccent,
                              size: 20,
                            )
                          : null,
                    ),
                    if (widget.user.isOnline)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: t.success.fg,
                            shape: BoxShape.circle,
                            border: Border.all(color: t.surface, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.user.fullName ?? widget.user.username,
                        style: GymTypography.bodyStrong.copyWith(
                          color: t.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        '@${widget.user.username}',
                        style: GymTypography.meta.copyWith(
                          color: t.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                _buildActionButton(t),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(GymTokens t) {
    if (_isLoading) {
      return SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(color: t.accent, strokeWidth: 2),
      );
    }

    switch (_friendshipStatus) {
      case FriendshipStatus.none:
        return _actionButton(
          label: 'افزودن',
          icon: LucideIcons.userPlus,
          bg: t.accent,
          fg: t.onAccent,
          filled: true,
          onPressed: _sendFriendRequest,
        );
      case FriendshipStatus.friends:
        return _actionButton(
          label: 'دوست',
          icon: LucideIcons.userCheck,
          fg: t.success.fg,
          borderColor: t.success.border,
          onPressed: widget.onViewProfile,
        );
      case FriendshipStatus.requestSent:
        return _actionButton(
          label: 'ارسال شد',
          icon: LucideIcons.clock,
          fg: t.warning.fg,
          borderColor: t.warning.border,
        );
      case FriendshipStatus.requestReceived:
        return _actionButton(
          label: 'تأیید',
          icon: LucideIcons.check,
          bg: t.success.fg,
          fg: Colors.white,
          filled: true,
          onPressed: _acceptFriendRequest,
        );
      case FriendshipStatus.requestRejected:
        return _actionButton(
          label: 'ارسال مجدد',
          icon: LucideIcons.userPlus,
          bg: t.accent,
          fg: t.onAccent,
          filled: true,
          onPressed: _sendFriendRequest,
        );
      case FriendshipStatus.blocked:
        return _actionButton(
          label: 'مسدود',
          icon: LucideIcons.userX,
          fg: t.danger.fg,
          borderColor: t.danger.border,
        );
    }
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color fg,
    Color? bg,
    Color? borderColor,
    bool filled = false,
    VoidCallback? onPressed,
  }) {
    if (filled) {
      return FilledButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(label, style: GymTypography.metaStrong.copyWith(color: fg)),
        style: FilledButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          minimumSize: const Size(0, 40),
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusSm),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label, style: GymTypography.metaStrong.copyWith(color: fg)),
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: borderColor ?? fg),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        minimumSize: const Size(0, 40),
        shape: const RoundedRectangleBorder(borderRadius: GymRadius.radiusSm),
      ),
    );
  }

  Future<void> _sendFriendRequest() async {
    try {
      await FriendshipService.sendFriendRequest(widget.user.id);
      SafeSetState.call(this, () {
        _friendshipStatus = FriendshipStatus.requestSent;
      });
      if (mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'درخواست دوستی به ${widget.user.username} ارسال شد',
              style: GymTypography.meta.copyWith(color: Colors.white),
            ),
            backgroundColor: t.success.fg,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GymErrorCopy.from(e),
              style: GymTypography.meta.copyWith(color: Colors.white),
            ),
            backgroundColor: t.danger.fg,
          ),
        );
      }
    }
  }

  Future<void> _acceptFriendRequest() async {
    try {
      await FriendshipService.acceptFriendRequestFromRequester(widget.user.id);
      SafeSetState.call(this, () {
        _friendshipStatus = FriendshipStatus.friends;
      });
      if (mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'درخواست دوستی پذیرفته شد',
              style: GymTypography.meta.copyWith(color: Colors.white),
            ),
            backgroundColor: t.success.fg,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final t = context.tokens;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              GymErrorCopy.from(e),
              style: GymTypography.meta.copyWith(color: Colors.white),
            ),
            backgroundColor: t.danger.fg,
          ),
        );
      }
    }
  }
}
