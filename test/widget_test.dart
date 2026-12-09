import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_demo/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({'waiting_tutorial_seen': true});
    store.favorites.clear();
    store.bookings.clear();
    await store.load();
  });
  test('찜과 예약이 저장되고 취소 상태가 유지된다', () async {
    store.toggle(1);
    await store.save();
    store.book(restaurants.first, 2, '2027-01-03', '18:00');
    await store.save();
    final copy = Store();
    await copy.load();
    expect(copy.favorites, contains(1));
    expect(copy.bookings.single.time, '18:00');
    copy.cancel(copy.bookings.single);
    await copy.save();
    final restored = Store();
    await restored.load();
    expect(restored.bookings.single.cancelled, isTrue);
  });
  testWidgets('예약 시간 선택과 확정 전 확인', (tester) async {
    await tester
        .pumpWidget(MaterialApp(home: BookingPage(r: restaurants.first)));
    expect(find.text('예약 내용 확인'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, '예약 내용 확인'))
            .onPressed,
        isNull);
    await tester.tap(find.text('18:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('예약 내용 확인'));
    await tester.pumpAndSettle();
    expect(find.text('예약 내용을 확인해 주세요'), findsOneWidget);
    expect(store.bookings, isEmpty);
    await tester.tap(find.text('예약 확정'));
    await tester.pumpAndSettle();
    expect(find.text('예약이 완료됐어요'), findsOneWidget);
    expect(store.bookings.single.time, '18:00');
  });
  testWidgets('검색어와 카테고리로 식당을 찾고 빈 결과 필터를 초기화한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pump();
    await tester.tap(find.text('검색').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '스시');
    await tester.pumpAndSettle();
    expect(find.text('스시 하루'), findsOneWidget);
    expect(find.text('온담'), findsNothing);
    await tester.tap(find.text('한식'));
    await tester.pumpAndSettle();
    expect(find.text('검색 결과가 없습니다'), findsOneWidget);
    await tester.tap(find.text('카테고리 초기화'));
    await tester.pumpAndSettle();
    expect(find.text('스시 하루'), findsOneWidget);
  });
  testWidgets('역할 선택 화면이 작은 모바일 웹 폭에서도 표시된다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이').last);
    await tester.pumpAndSettle();
    expect(find.text('일반 사용자'), findsOneWidget);
    expect(find.text('식당 운영자'), findsOneWidget);
    expect(find.text('플랫폼 관리자'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('예약 내역에서 취소를 확인한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    store.book(restaurants.first, 2, '2027-01-03', '18:00');
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pump();
    await tester.tap(find.text('예약').last);
    await tester.pumpAndSettle();
    expect(find.text('예약 완료 (데모)'), findsNothing);
    expect(find.textContaining('예약 완료 (데모)'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('예약을 취소할까요?'), findsOneWidget);
    await tester.tap(find.text('예약 취소'));
    await tester.pumpAndSettle();
    expect(store.bookings.single.cancelled, isTrue);
    expect(find.textContaining('취소됨'), findsOneWidget);
  });
}
