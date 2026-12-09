import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/waiting_tutorial.dart';
import 'package:table_demo/main.dart' show Shell;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('tutorial is shown only on first visit and skip is remembered', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pumpAndSettle();
    expect(find.text('직접 눌러보는 튜토리얼'), findsOneWidget);
    await tester.tap(find.text('닫기')); await tester.pumpAndSettle();
    expect(find.text('직접 눌러보는 튜토리얼'), findsNothing);
    await tester.pumpWidget(const SizedBox()); await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: Shell())); await tester.pumpAndSettle();
    expect(find.text('직접 눌러보는 튜토리얼'), findsNothing);
  });
  testWidgets('customer registers; staff serves preceding teams and calls customer', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WaitingTutorialPage()));
    await tester.tap(find.text('원격 웨이팅 접수')); await tester.pumpAndSettle();
    expect(find.text('내 대기번호 3번'), findsOneWidget);
    expect(find.text('내 앞 2팀'), findsOneWidget);
    await tester.ensureVisible(find.text('매장 화면으로 이동'));
    await tester.tap(find.text('매장 화면으로 이동')); await tester.pumpAndSettle();
    for (var i=0;i<2;i++) {
      await tester.tap(find.text('다음 순서 호출')); await tester.pumpAndSettle();
      await tester.tap(find.text('입장 완료')); await tester.pumpAndSettle();
    }
    await tester.tap(find.text('다음 순서 호출')); await tester.pumpAndSettle();
    expect(find.text('3번 · 2명 (나)'), findsOneWidget);
    await tester.tap(find.text('입장 완료')); await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('내 대기표 확인'));
    await tester.tap(find.text('내 대기표 확인')); await tester.pumpAndSettle();
    expect(find.text('2명 · 입장 완료'), findsOneWidget);
    expect(find.textContaining('모두 체험했어요'), findsOneWidget);
  });
  testWidgets('postpone moves only the simulated customer and reset clears state', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WaitingTutorialPage()));
    await tester.tap(find.text('원격 웨이팅 접수')); await tester.pumpAndSettle();
    await tester.tap(find.text('순서 미루기 (0/3)')); await tester.pumpAndSettle();
    expect(find.text('내 앞 3팀'), findsOneWidget);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, '순서 미루기 (1/3)')).onPressed, isNull);
    await tester.tap(find.text('처음부터')); await tester.pumpAndSettle();
    expect(find.text('원격 웨이팅 접수'), findsOneWidget);
    expect(find.text('내 대기번호 3번'), findsNothing);
  });
}
