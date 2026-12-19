import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/admin/screens/admin_app_access_control_screen.dart';
import 'package:gymaipro/admin/screens/admin_broadcast_screen.dart';
import 'package:gymaipro/admin/screens/admin_discount_codes_screen.dart';
import 'package:gymaipro/services/app_access_control_service.dart';
import 'package:gymaipro/utils/version_utils.dart';

void main() {
  group('AppAccessConfig.fromMap', () {
    test('defaults aiChatEnabled to true when key is missing or null', () {
      final omitted = AppAccessConfig.fromMap(const <String, dynamic>{});
      final explicitNull = AppAccessConfig.fromMap(const <String, dynamic>{
        'ai_chat_enabled': null,
      });
      final explicitFalse = AppAccessConfig.fromMap(const <String, dynamic>{
        'ai_chat_enabled': false,
      });

      expect(omitted.aiChatEnabled, isTrue);
      expect(explicitNull.aiChatEnabled, isTrue);
      expect(explicitFalse.aiChatEnabled, isFalse);
    });
  });

  group('VersionUtils', () {
    test('normalizes Persian and Arabic-Indic digits and compares semver', () {
      expect(VersionUtils.normalizeDigits('۱.۴.۲'), '1.4.2');
      expect(VersionUtils.normalizeDigits('٢.٠.١'), '2.0.1');
      expect(VersionUtils.isValidVersion('۱.۲.۳'), isTrue);
      expect(VersionUtils.isValidVersion('1.2'), isTrue);
      expect(VersionUtils.isValidVersion('abc'), isFalse);
      expect(VersionUtils.isGreaterThan('۱.۵.۰', '1.4.9'), isTrue);
      expect(VersionUtils.isLessThan('1.2.0-beta', '1.2.1'), isTrue);
    });
  });

  group('AdminAppAccessControlScreen.validateInputs', () {
    test('rejects minVersion greater than latestVersion', () {
      final err = AdminAppAccessControlScreen.validateInputs(
        minVersion: '2.0.0',
        latestVersion: '1.9.0',
        updateUrl: 'https://gymaipro.ir/download',
      );
      expect(err, isNotNull);
    });

    test('rejects http:// and bare https:// URLs', () {
      expect(
        AdminAppAccessControlScreen.validateInputs(
          minVersion: '1.2.0',
          latestVersion: '1.4.0',
          updateUrl: 'http://gymaipro.ir/apk',
        ),
        isNotNull,
      );
      expect(
        AdminAppAccessControlScreen.validateInputs(
          minVersion: '1.2.0',
          latestVersion: '1.4.0',
          updateUrl: 'https://',
        ),
        isNotNull,
      );
    });

    test('accepts Persian semver digits and valid https URL', () {
      final err = AdminAppAccessControlScreen.validateInputs(
        minVersion: '۱.۲.۰',
        latestVersion: '۱.۴.۰',
        updateUrl: 'https://gymaipro.ir/app',
      );
      expect(err, isNull);
    });
  });

  group('AdminBroadcastScreen guards', () {
    test('enforces Type-to-Confirm on all-user blasts including topic=all', () {
      expect(AdminBroadcastScreen.requiresTypeToConfirm('all'), isTrue);
      expect(
        AdminBroadcastScreen.requiresTypeToConfirm('topic', topic: 'all'),
        isTrue,
      );
      expect(
        AdminBroadcastScreen.requiresTypeToConfirm('topic', topic: 'athletes'),
        isFalse,
      );
      expect(
        AdminBroadcastScreen.requiresTypeToConfirm('inactive_7d'),
        isFalse,
      );
    });

    test('validates optional https image URLs', () {
      expect(AdminBroadcastScreen.isValidOptionalHttpsUrl(''), isTrue);
      expect(
        AdminBroadcastScreen.isValidOptionalHttpsUrl(
          'https://cdn.gymaipro.ir/banner.jpg',
        ),
        isTrue,
      );
      expect(
        AdminBroadcastScreen.isValidOptionalHttpsUrl(
          'http://cdn.gymaipro.ir/banner.jpg',
        ),
        isFalse,
      );
      expect(AdminBroadcastScreen.isValidOptionalHttpsUrl('https://'), isFalse);
    });
  });

  group('AdminDiscountCodesScreen.validateDiscountInput', () {
    final now = DateTime(2026, 6, 1, 12);

    test('rejects zero/negative fixed discount and >100 percentage', () {
      expect(
        AdminDiscountCodesScreen.validateDiscountInput(
          code: 'SAVE10',
          type: 'fixed',
          rawValue: 0,
          now: now,
        ),
        isNotNull,
      );
      expect(
        AdminDiscountCodesScreen.validateDiscountInput(
          code: 'SAVE10',
          type: 'fixed',
          rawValue: -5000,
          now: now,
        ),
        isNotNull,
      );
      expect(
        AdminDiscountCodesScreen.validateDiscountInput(
          code: 'SAVE10',
          type: 'percentage',
          rawValue: 101,
          now: now,
        ),
        isNotNull,
      );
    });

    test('rejects invalid code format and past expiry date', () {
      expect(
        AdminDiscountCodesScreen.validateDiscountInput(
          code: 'تخفیف!',
          type: 'percentage',
          rawValue: 15,
          now: now,
        ),
        isNotNull,
      );
      expect(
        AdminDiscountCodesScreen.validateDiscountInput(
          code: 'SUMMER25',
          type: 'percentage',
          rawValue: 25,
          expiryDate: DateTime(2026, 5, 1),
          now: now,
        ),
        isNotNull,
      );
    });

    test('accepts valid fixed & percentage discount codes with future expiry', () {
      expect(
        AdminDiscountCodesScreen.validateDiscountInput(
          code: 'NOWRUZ_20',
          type: 'fixed',
          rawValue: 50000,
          maxUsage: 100,
          expiryDate: DateTime(2026, 7, 1),
          now: now,
        ),
        isNull,
      );
    });
  });
}
