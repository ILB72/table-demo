import 'package:flutter_test/flutter_test.dart';
import 'package:table_demo/weather.dart';

void main() {
  test('selects weather for the requested Seoul visit hour', () {
    final weather = VisitWeather.fromResponse(
      {
        'hourly': {
          'time': ['2026-12-12T17:00', '2026-12-12T18:00'],
          'temperature_2m': [8.2, 6.6],
          'precipitation_probability': [20, 75],
          'weather_code': [2, 61],
        }
      },
      date: '2026-12-12',
      time: '18:30',
    );

    expect(weather, isNotNull);
    expect(weather!.temperature, 7);
    expect(weather.rainChance, 75);
    expect(weather.description, '비');
    expect(weather.visitTip, contains('우산'));
  });

  test('returns no reading when the requested hour is absent', () {
    final weather = VisitWeather.fromResponse(
      {
        'hourly': {
          'time': ['2026-12-12T17:00'],
          'temperature_2m': [8],
          'precipitation_probability': [0],
          'weather_code': [0],
        }
      },
      date: '2026-12-12',
      time: '18:00',
    );

    expect(weather, isNull);
  });
}
