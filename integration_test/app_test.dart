import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_demo/main.dart' as app;

void main() {
 IntegrationTestWidgetsFlutterBinding.ensureInitialized();
 testWidgets('Android에서 검색, 찜, 예약 및 취소 흐름', (tester) async {
   final prefs=await SharedPreferences.getInstance();
   await prefs.clear(); app.store.favorites.clear(); app.store.bookings.clear();
   app.main(); await tester.pumpAndSettle(const Duration(seconds: 2));
   await tester.tap(find.text('검색').last); await tester.pumpAndSettle();
   await tester.enterText(find.byType(TextField), '스시'); await tester.pumpAndSettle();
   expect(find.text('스시 하루'), findsOneWidget);
   FocusManager.instance.primaryFocus?.unfocus(); await tester.pumpAndSettle();
   await tester.ensureVisible(find.text('스시 하루')); await tester.pumpAndSettle();
   await tester.tap(find.text('스시 하루')); await tester.pumpAndSettle();
   expect(find.text('식당 소개'), findsOneWidget);
   await tester.tap(find.byIcon(Icons.favorite_border).first); await tester.pumpAndSettle();
   expect(app.store.favorites, contains(3));
   await tester.tap(find.text('예약하기')); await tester.pumpAndSettle();
   await tester.tap(find.text('18:00')); await tester.pumpAndSettle();
   await tester.tap(find.text('예약 내용 확인')); await tester.pumpAndSettle();
   expect(find.text('예약 내용을 확인해 주세요'), findsOneWidget);
   await tester.tap(find.text('예약 확정')); await tester.pumpAndSettle();
   expect(find.text('예약이 완료됐어요'), findsOneWidget);
   await tester.tap(find.text('확인')); await tester.pumpAndSettle();
   await tester.tap(find.text('예약').last); await tester.pumpAndSettle();
   expect(find.textContaining('예약 완료 (데모)'), findsOneWidget);
   await tester.tap(find.text('취소')); await tester.pumpAndSettle();
   await tester.tap(find.text('예약 취소')); await tester.pumpAndSettle();
   expect(find.textContaining('취소됨'), findsOneWidget);
 });
}


