import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_demo/role_tutorial.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('restaurant walkthrough demonstrates reception and seating',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: RoleTutorialPage(restaurant: true)));
    expect(find.text('연습 1 / 4'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsOneWidget);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(find.text('접수 마감 · 새 요청을 받지 않음'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('호출'));
    await tester.pumpAndSettle();
    expect(find.text('호출 완료 · 고객 확인 대기'), findsOneWidget);
    await tester.tap(find.text('입장 확인'));
    await tester.pumpAndSettle();
    expect(find.text('입장 완료'), findsOneWidget);
  });

  testWidgets(
      'platform walkthrough filters stores and inspects selected status',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: RoleTutorialPage(restaurant: false)));
    expect(find.text('운영 현황을 살펴봐요'), findsOneWidget);
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마감'));
    await tester.pumpAndSettle();
    expect(find.text('온담'), findsNothing);
    expect(find.text('비아 세라'), findsOneWidget);
    await tester.tap(find.text('비아 세라'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
    expect(find.text('비아 세라 · 일시 마감'), findsOneWidget);
  });

  testWidgets('first-run tutorial completion is separate by role',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => Scaffold(
                    body: TextButton(
                  onPressed: () =>
                      showFirstRunTutorial(context, FirstRunRole.restaurant),
                  child: const Text('식당 운영자 열기'),
                )))));
    await tester.tap(find.text('식당 운영자 열기'));
    await tester.pumpAndSettle();
    expect(find.text('식당 운영 연습'), findsOneWidget);
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('walkthrough_restaurant_v1'), isTrue);
    expect(prefs.getBool('walkthrough_platform_admin_v1'), isNull);
  });
}
