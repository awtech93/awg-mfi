import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:awg_mfi_client_portal/core/theme/theme_factory.dart';
import 'package:awg_mfi_client_portal/features/goals/presentation/goals_screens.dart';
import 'package:awg_mfi_client_portal/features/savings_products/presentation/savings_products_screens.dart';
import 'package:awg_mfi_client_portal/features/wallet/presentation/wallet_screens.dart';

Widget _wrap(Widget child) => ProviderScope(
      child: MaterialApp(
        theme: FiThemeFactory.buildLightTheme(),
        home: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('WalletScreen is single-currency with NO Convert button', (tester) async {
    await tester.pumpWidget(_wrap(const WalletScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('WALLET BALANCE (XAF)'), findsOneWidget);
    expect(find.text('Deposit'), findsOneWidget);
    expect(find.text('Withdraw'), findsOneWidget);
    expect(find.text('Convert'), findsNothing);
    expect(find.text('My QR'), findsOneWidget);
  });

  testWidgets('SavingsProductsScreen renders MFI savings catalog', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(const SavingsProductsScreen()));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Savings Products'), findsOneWidget);
    expect(find.text('Flexible Everyday Savings'), findsOneWidget);
    expect(find.text('Term Deposit (DAT 6M+)'), findsOneWidget);
  });

  testWidgets('CreateGoalScreen starts with Goal Details then links Savings Product', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrap(const CreateGoalScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Step 1 of 3 · Goal Details & Schedule'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Shop Reserve');
    await tester.tap(find.text('Next: Select Savings Product'));
    await tester.pumpAndSettle();

    expect(find.text('Step 2 of 3 · Link Savings Product'), findsOneWidget);
    expect(find.text('Contractual Goal Savings'), findsOneWidget);
    expect(find.text('Term Deposit (DAT 6M+)'), findsOneWidget);
  });
}
