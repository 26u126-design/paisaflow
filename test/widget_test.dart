import 'package:flutter_test/flutter_test.dart';
import 'package:paisaflow/core/models.dart';
import 'package:paisaflow/core/store.dart';
import 'package:paisaflow/core/upi_parser.dart';
import 'package:paisaflow/main.dart';

void main() {
  group('UpiNotificationParser', () {
    test('parses GPay debit notification cleanly', () {
      final ts = DateTime(2026, 12, 19, 10, 0, 0);
      final parsed = UpiNotificationParser.parse(
        title: 'Swiggy',
        body: 'Paid ₹425.50 to Swiggy using Google Pay UPI',
        packageName: 'com.google.android.apps.nbu.paisa.user',
        timestamp: ts,
      );
      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 42550);
      expect(parsed.direction, TxnDirection.debit);
      expect(parsed.merchant, 'Swiggy');
      expect(parsed.isAtmWithdrawal, isFalse);
    });

    test('parses UPI credit notification', () {
      final parsed = UpiNotificationParser.parse(
        title: 'Google Pay',
        body: 'You received ₹1,200 from Rahul Kumar via UPI',
        packageName: 'com.google.android.apps.nbu.paisa.user',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amountPaise, 120000);
      expect(parsed.direction, TxnDirection.credit);
    });

    test('detects ATM withdrawal for Bank -> Cash transfer suggestion', () {
      final parsed = UpiNotificationParser.parse(
        title: 'HDFC Bank Alert',
        body: 'Rs.2,000.00 withdrawn via ATM Cash WDL from A/c XX1234',
        packageName: 'com.snapwork.hdfc',
      );
      expect(parsed, isNotNull);
      expect(parsed!.isAtmWithdrawal, isTrue);
      expect(parsed.merchant, 'ATM Cash Withdrawal');
    });

    test('ignores OTP and collect requests', () {
      final otp = UpiNotificationParser.parse(
        title: 'Bank OTP',
        body: 'Your OTP for ₹500 txn is 123456',
        packageName: 'com.snapwork.hdfc',
      );
      final collect = UpiNotificationParser.parse(
        title: 'Google Pay',
        body: 'Rahul requested ₹300 from you',
        packageName: 'com.google.android.apps.nbu.paisa.user',
      );
      expect(otp, isNull);
      expect(collect, isNull);
    });

    test('dedup hash matches within same 120s window', () {
      final t1 = DateTime(2026, 12, 19, 10, 0, 10);
      final t2 = DateTime(2026, 12, 19, 10, 1, 20);
      final h1 = UpiNotificationParser.buildDedupHash(
        amountPaise: 30000,
        direction: TxnDirection.debit,
        merchant: 'Zomato!',
        timestamp: t1,
      );
      final h2 = UpiNotificationParser.buildDedupHash(
        amountPaise: 30000,
        direction: TxnDirection.debit,
        merchant: 'zomato',
        timestamp: t2,
      );
      expect(h1, h2);
    });
  });

  group('MathEvaluator', () {
    test('evaluates inline calculator expressions safely', () {
      expect(MathEvaluator.evaluate('120+45*2'), 210);
      expect(MathEvaluator.evaluate('(50+30)÷4'), 20);
      expect(MathEvaluator.evaluate('12.5×2'), 25);
      expect(MathEvaluator.evaluate('10/0'), isNull);
      expect(MathEvaluator.evaluate(''), isNull);
    });
  });

  group('ExpenseStore', () {
    test('deduplicates notifications & converts ATM to Cash transfer', () async {
      final store = ExpenseStore(useDatabase: false);
      await store.init();
      final initialCash = store.accountById('cash').balancePaise;
      final initialBank = store.accountById('upi_bank').balancePaise;

      final parsed = UpiNotificationParser.parse(
        title: 'Zomato',
        body: 'Paid ₹250 to Zomato via UPI',
        packageName: 'com.google.android.apps.nbu.paisa.user',
        timestamp: DateTime(2026, 12, 19, 12, 0, 5),
      )!;
      expect(await store.ingestParsedNotification(parsed), isTrue);
      expect(await store.ingestParsedNotification(parsed), isFalse);

      final atm = UpiNotificationParser.parse(
        title: 'ICICI',
        body: 'INR 1000 withdrawn via ATM Cash Withdrawal',
        packageName: 'com.csam.icici.bank.imobile',
      )!;
      await store.ingestParsedNotification(atm);
      final atmTxn = store.transactions.firstWhere((t) => t.isAtmSuggestion);
      await store.convertAtmToCashTransfer(atmTxn.id);

      expect(store.accountById('cash').balancePaise, initialCash + 100000);
      expect(
        store.accountById('upi_bank').balancePaise,
        initialBank - 25000 - 100000,
      );
      expect(store.exportCsv(), contains('Zomato'));
    });

    test('computes daily safe-to-spend budget pace', () async {
      final store = ExpenseStore(useDatabase: false);
      await store.init();
      final pace = store.computeBudgetPace(DateTime(2026, 12, 19));
      expect(pace.daysTotal, 31);
      expect(pace.daysLeft, 13);
      expect(pace.budgetPaise, 2500000);
    });
  });

  testWidgets('PaisaFlow renders Home, Insights, Review, Settings',
      (tester) async {
    final store = ExpenseStore(useDatabase: false);
    await store.init();
    await tester.pumpWidget(PaisaFlowApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('PaisaFlow'), findsOneWidget);
    expect(find.text('- Cash'), findsOneWidget);
    expect(find.text('- UPI'), findsOneWidget);

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Nature of Spending'), findsOneWidget);
    expect(find.text('28-Day Spending Heatmap'), findsOneWidget);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.text('UPI Auto-Capture Inbox'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy & Controls'), findsOneWidget);

    // Return home & open calculator sheet
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    final cashBtn = find.text('- Cash');
    await tester.ensureVisible(cashBtn);
    await tester.pumpAndSettle();
    await tester.tap(cashBtn);
    await tester.pumpAndSettle();
    expect(find.text('Save Cash Expense'), findsOneWidget);
  });
}
