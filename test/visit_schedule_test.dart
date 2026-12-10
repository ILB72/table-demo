import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/waiting.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('매장 운영시간과 간격으로 예약 신청 시간을 계산한다', () {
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
}
