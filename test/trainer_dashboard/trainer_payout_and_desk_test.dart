import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/payment/models/payout_request.dart';
import 'package:gymaipro/payment/utils/card_input_formatter.dart';
import 'package:gymaipro/trainer_dashboard/screens/trainer_payout_request_screen.dart';
import 'package:gymaipro/trainer_dashboard/trainer_desk_tabs.dart';

void main() {
  group('TrainerPayoutRequestScreen card validation & formatter', () {
    test('accepts valid Luhn 16-digit cards with English or Persian digits', () {
      // Standard Luhn-valid 16-digit card numbers (sum = 50)
      expect(
        TrainerPayoutRequestScreen.isValidIranianCardNumber('6037991111111112'),
        isTrue,
      );
      expect(
        TrainerPayoutRequestScreen.isValidIranianCardNumber(
          '۶۰۳۷ ۹۹۱۱ ۱۱۱۱ ۱۱۱۲',
        ),
        isTrue,
      );
      expect(
        TrainerPayoutRequestScreen.isValidIranianCardNumber(
          '6037-9911-1111-1112',
        ),
        isTrue,
      );
    });

    test('rejects all-zero, wrong length, and Luhn-invalid card numbers', () {
      expect(
        TrainerPayoutRequestScreen.isValidIranianCardNumber('0000000000000000'),
        isFalse,
      );
      expect(
        TrainerPayoutRequestScreen.isValidIranianCardNumber('6037991111111119'),
        isFalse,
      );
      expect(
        TrainerPayoutRequestScreen.isValidIranianCardNumber('603799111111'),
        isFalse,
      );
    });

    test('CardNumberInputFormatter normalizes pasted Persian digits and spaces', () {
      final formatter = CardNumberInputFormatter();
      final result = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: '۶۰۳۷-۹۹۱۱-۱۱۱۱-۱۱۱۸۹۹۹'),
      );
      expect(result.text, '6037 9911 1111 1118');
    });
  });

  group('PayoutRequest formatting', () {
    test('formats amounts with Persian digits and thousand separators', () {
      final req = PayoutRequest(
        id: 'p1',
        trainerId: 't1',
        amount: 15000000, // 1,500,000 toman
        cardNumber: '6037991111111118',
        cardOwnerName: 'مربی تست',
        status: PayoutRequestStatus.pending,
        createdAt: DateTime(2026, 12, 19),
      );
      expect(req.formattedAmount, '۱٬۵۰۰٬۰۰۰ تومان');
      expect(req.formattedPenaltyAmount, 'بدون جریمه');
    });
  });

  group('TrainerDeskTabs mapping', () {
    test('maps overview, requests, checkIns, finance, and null safely', () {
      expect(
        TrainerDeskTabs.sectionForIndex(null),
        TrainerConsoleSection.overview,
      );
      expect(
        TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.requests),
        TrainerConsoleSection.requests,
      );
      expect(
        TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.checkIns),
        TrainerConsoleSection.checkIns,
      );
      expect(
        TrainerDeskTabs.sectionForIndex(TrainerDeskTabs.finance),
        TrainerConsoleSection.finance,
      );
      expect(TrainerDeskTabs.last, 9);
    });
  });
}
