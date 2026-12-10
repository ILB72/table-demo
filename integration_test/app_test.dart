import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_demo/account.dart';
import 'package:table_demo/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android에서 검색과 회원가입 화면을 확인한다', (tester) async {
    SharedPreferences.setMockInitialValues({'waiting_tutorial_seen': true});
    app.store.favorites.clear();
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 2));

    await tester.tap(find.text('검색').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '스시');
    await tester.pumpAndSettle();
    expect(find.text('스시 하루'), findsOneWidget);

    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그인').first);
    await tester.pumpAndSettle();
    expect(find.byType(AccountPage), findsOneWidget);
    await tester.tap(find.text('회원가입'));
    await tester.pumpAndSettle();
    expect(find.text('이메일로 가입하기'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
