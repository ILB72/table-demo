import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/waiting.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('방문 신청에서 날짜와 희망 시간을 선택할 수 있다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(const MaterialApp(
      home: WaitingJoinPage(
        storeId: 1,
        storeName: '온담',
        channel: 'visit',
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('방문 희망 날짜'), findsOneWidget);
    expect(find.text('방문 희망 시간'), findsOneWidget);
    final dateButton = find.byIcon(Icons.calendar_month);
    await tester.ensureVisible(dateButton);
    await tester.tap(dateButton);
    await tester.pumpAndSettle();
    expect(find.text('방문 희망 날짜 선택'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();

    final timeSlot = find.widgetWithText(ChoiceChip, '18:30');
    await tester.ensureVisible(timeSlot);
    await tester.tap(timeSlot);
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(timeSlot).selected, isTrue);
  });
}
