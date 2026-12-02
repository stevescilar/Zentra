import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zentra/app/zentra_app.dart';
import 'package:zentra/data/repositories/finance_repository.dart';
import 'package:zentra/data/services/database_service.dart';
import 'package:zentra/data/services/sms_parser_service.dart';
import 'package:zentra/data/services/sms_platform_service.dart';

void main() {
  testWidgets('Zentra app renders dashboard and navigates core tabs',
      (WidgetTester tester) async {
    late DatabaseService dbService;
    late FinanceRepository repo;

    await tester.runAsync(() async {
      dbService = DatabaseService(inMemory: true);
      repo = FinanceRepository(
        databaseService: dbService,
        smsParserService: const SmsParserService(),
        smsPlatformService: SmsPlatformService(),
      );
      await repo.initialize();
    });

    await tester.pumpWidget(ZentraApp(repository: repo));
    await tester.pumpAndSettle();

    expect(find.text('Zentra'), findsOneWidget);
    expect(find.text('Total Net Worth'), findsOneWidget);
    expect(find.text('Wallets'), findsOneWidget);

    // Toggle Hide Balances privacy mode
    await tester.tap(find.byIcon(Icons.visibility_outlined).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('••••••'), findsWidgets);
    await tester.tap(find.byIcon(Icons.visibility_off_outlined).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('••••••'), findsNothing);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));

    // Navigate to Analytics tab and switch between Daily / Monthly / Yearly
    await tester.tap(find.text('Analytics'));
    await tester.pumpAndSettle();
    expect(find.text('Daily'), findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
    expect(find.text('Yearly'), findsOneWidget);

    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();
    expect(find.text('Monthly Income vs Expense'), findsOneWidget);

    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('Yearly Income vs Expense'), findsOneWidget);

    // Navigate to Plan tab and open Loans segment
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Loans'));
    await tester.pumpAndSettle();
    expect(find.text('Outstanding Loan Balance'), findsOneWidget);

    // Navigate to SMS tab
    await tester.tap(find.text('SMS'));
    await tester.pumpAndSettle();
    expect(find.text('SMS Auto-Tracker'), findsOneWidget);

    // Open Quick Add modal
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pumpAndSettle();
    expect(find.text('New Transaction'), findsOneWidget);

    await tester.runAsync(() async {
      repo.dispose();
      await dbService.close();
    });
  });
}
