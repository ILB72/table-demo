import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_demo/account.dart';
import 'package:table_demo/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({'waiting_tutorial_seen': true});
    store.favorites.clear();
    await store.load();
  });
  test('찜 목록은 기기에 저장된다', () async {
    store.toggle(1);
    await store.save();
    final copy = Store();
    await copy.load();
    expect(copy.favorites, contains(1));
  });
  testWidgets('계정 화면에서 이메일 가입과 소셜 로그인을 선택할 수 있다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AccountPage()));
    await tester.pumpAndSettle();
    expect(find.text('로그인'), findsNWidgets(2));
    await tester.tap(find.text('회원가입'));
    await tester.pumpAndSettle();
    expect(find.text('이름'), findsOneWidget);
    expect(find.text('이메일로 가입하기'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -520));
    await tester.pumpAndSettle();
    expect(find.text('Google로 계속하기'), findsOneWidget);
    expect(find.text('카카오로 계속하기'), findsOneWidget);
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
  testWidgets('예약 내역은 계정 로그인 후 불러온다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    await tester.pump();
    await tester.tap(find.text('예약').last);
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 예약 내역을 확인할 수 있어요.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
