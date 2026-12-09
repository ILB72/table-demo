import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/waiting_tutorial.dart';
import 'package:table_demo/main.dart' show Shell;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('tutorial appears once and skip persists', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pumpAndSettle();
    expect(find.text('가고 싶은 식당을 골라요'), findsOneWidget);
    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pumpAndSettle();
    expect(find.text('가고 싶은 식당을 골라요'), findsNothing);
  });
  testWidgets('customer selects restaurant, registers and sees simulated call',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WaitingTutorialPage()));
    await tester.tap(find.text('예시 식당 선택'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('인원 늘리기'));
    await tester.pumpAndSettle();
    expect(find.text('3명'), findsOneWidget);
    await tester.tap(find.text('연습 대기 접수'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 2팀'), findsOneWidget);
    await tester.ensureVisible(find.text('시간 흐름 체험'));
    await tester.tap(find.text('시간 흐름 체험'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 1팀'), findsOneWidget);
    await tester.tap(find.text('시간 흐름 체험'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 0팀'), findsOneWidget);
    await tester.tap(find.text('시간 흐름 체험'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tutorial_called')), findsOneWidget);
    expect(find.text('3명 · 입장 호출'), findsOneWidget);
    expect(find.textContaining('실제 푸시'), findsOneWidget);
  });
  testWidgets('walkthrough fits a narrow phone', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: WaitingTutorialPage()));
    await tester.ensureVisible(find.text('예시 식당 선택'));
    await tester.tap(find.text('예시 식당 선택'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('연습 대기 접수'));
    await tester.tap(find.text('연습 대기 접수'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -220));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('시간 흐름 체험'));
    await tester.tap(find.text('시간 흐름 체험'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 1팀'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('postpone and cancel stay within practice', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WaitingTutorialPage()));
    await tester.tap(find.text('예시 식당 선택'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('연습 대기 접수'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('맨 뒤로 미루기 (0/3)'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 3팀'), findsOneWidget);
    await tester.tap(find.text('연습 취소'));
    await tester.pumpAndSettle();
    expect(find.text('연습 대기를 취소할까요?'), findsOneWidget);
    await tester.tap(find.text('취소하기'));
    await tester.pumpAndSettle();
    expect(find.text('가고 싶은 식당을 골라요'), findsOneWidget);
  });
  testWidgets('customer tutorial demonstrates yielding exactly one place',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WaitingTutorialPage()));
    await tester.tap(find.text('예시 식당 선택'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('연습 대기 접수'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 2팀'), findsOneWidget);
    await tester.tap(find.text('다음 팀에 한 칸 양보'));
    await tester.pumpAndSettle();
    expect(find.text('내 앞 3팀'), findsOneWidget);
    expect(find.text('다음 팀에 한 칸 양보'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
