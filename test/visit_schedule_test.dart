import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/waiting.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('매장 영업시간과 간격으로 방문 신청 시간을 계산한다', () {
    final tomorrow = DateTime(2026, 12, 11);
    expect(
        buildVisitSlots(
            openTime: '10:15',
            closeTime: '12:00',
            intervalMinutes: 15,
            visitDate: tomorrow,
            now: DateTime(2026, 12, 10, 22)),
        ['10:15', '10:30', '10:45', '11:00', '11:15', '11:30', '11:45']);
    expect(
        buildVisitSlots(
            openTime: '10:15',
            closeTime: '12:00',
            intervalMinutes: 30,
            visitDate: DateTime(2026, 12, 10),
            now: DateTime(2026, 12, 10, 10, 30)),
        ['10:45', '11:15', '11:45']);
    expect(
        buildVisitSlots(
            openTime: '10:15',
            closeTime: '12:00',
            intervalMinutes: 20,
            visitDate: tomorrow,
            now: DateTime(2026, 12, 10)),
        isEmpty);
  });

  testWidgets('방문 신청에서 날짜를 선택하고 매장 시간 설정을 표시한다', (tester) async {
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
    expect(find.text('매장에서 설정한 신청 시간을 불러오는 중…'), findsOneWidget);
    final dateButton = find.byIcon(Icons.calendar_month);
    await tester.ensureVisible(dateButton);
    await tester.tap(dateButton);
    await tester.pumpAndSettle();
    expect(find.text('방문 희망 날짜 선택'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
  });
}
