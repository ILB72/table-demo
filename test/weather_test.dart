import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/weather.dart';

void main() {
  test('parses the KMA proxy response and generates visit advice', () {
    final weather = VisitWeather.fromResponse({
      'temperature': 7.2,
      'rainChance': 75,
      'weatherCode': 61,
      'issuedAt': '20261211 2300',
      'source': 'KMA',
    });

    expect(weather, isNotNull);
    expect(weather!.temperature, 7);
    expect(weather.rainChance, 75);
    expect(weather.description, '비');
    expect(weather.visitTip, contains('우산'));
    expect(weather.issuedAt, '20261211 2300');
  });

  test('returns no reading for an incomplete provider response', () {
    expect(VisitWeather.fromResponse({'error': 'provider unavailable'}), isNull);
  });
}
