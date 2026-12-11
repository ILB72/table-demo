import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class VisitWeather {
  final int temperature;
  final int rainChance;
  final int code;

  const VisitWeather(this.temperature, this.rainChance, this.code);

  String get description => switch (code) {
        0 => '맑음',
        1 => '대체로 맑음',
        2 => '구름 조금',
        3 => '흐림',
        45 || 48 => '안개',
        51 || 53 || 55 || 56 || 57 => '이슬비',
        61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => '비',
        71 || 73 || 75 || 77 || 85 || 86 => '눈',
        95 || 96 || 99 => '뇌우',
        _ => '날씨 확인'
      };

  IconData get icon => switch (code) {
        0 || 1 => Icons.wb_sunny_outlined,
        2 || 3 => Icons.cloud_outlined,
        45 || 48 => Icons.foggy,
        51 ||
        53 ||
        55 ||
        56 ||
        57 ||
        61 ||
        63 ||
        65 ||
        66 ||
        67 ||
        80 ||
        81 ||
        82 =>
          Icons.umbrella_outlined,
        71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit,
        95 || 96 || 99 => Icons.thunderstorm_outlined,
        _ => Icons.cloud_outlined
      };

  String get visitTip => rainChance >= 50
      ? '비가 올 가능성이 있어요. 우산을 챙겨 주세요.'
      : temperature <= 5
          ? '기온이 낮아요. 따뜻하게 입고 방문해 주세요.'
          : temperature >= 30
              ? '더운 날씨가 예상돼요. 이동 중 수분을 챙겨 주세요.'
              : '방문 시간대의 동네 예보예요.';

  static VisitWeather? fromResponse(Map<String, dynamic> json,
      {required String date, required String time}) {
    final hourly = json['hourly'];
    if (hourly is! Map<String, dynamic>) return null;
    final times = hourly['time'];
    final temperatures = hourly['temperature_2m'];
    final rains = hourly['precipitation_probability'];
    final codes = hourly['weather_code'];
    if (times is! List ||
        temperatures is! List ||
        rains is! List ||
        codes is! List) {
      return null;
    }
    final hour = time.split(':').first.padLeft(2, '0');
    final index =
        times.indexWhere((value) => value.toString() == '${date}T$hour:00');
    if (index < 0 ||
        index >= temperatures.length ||
        index >= rains.length ||
        index >= codes.length) {
      return null;
    }
    final temperature = temperatures[index];
    final rain = rains[index];
    final code = codes[index];
    if (temperature is! num || rain is! num || code is! num) return null;
    return VisitWeather(temperature.round(), rain.round(), code.toInt());
  }
}

class VisitWeatherCard extends StatefulWidget {
  final String area;
  final double latitude;
  final double longitude;
  final DateTime date;
  final String time;

  const VisitWeatherCard({
    super.key,
    required this.area,
    required this.latitude,
    required this.longitude,
    required this.date,
    required this.time,
  });

  @override
  State<VisitWeatherCard> createState() => _VisitWeatherCardState();
}

class _VisitWeatherCardState extends State<VisitWeatherCard> {
  late Future<VisitWeather?> forecast;

  String get _date =>
      '${widget.date.year.toString().padLeft(4, '0')}-${widget.date.month.toString().padLeft(2, '0')}-${widget.date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    forecast = _load();
  }

  @override
  void didUpdateWidget(covariant VisitWeatherCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date ||
        oldWidget.time != widget.time ||
        oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      forecast = _load();
    }
  }

  Future<VisitWeather?> _load() async {
    final day = DateUtils.dateOnly(widget.date);
    final today = DateUtils.dateOnly(DateTime.now());
    if (day.isBefore(today) || day.difference(today).inDays > 15) return null;

    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': widget.latitude.toStringAsFixed(4),
      'longitude': widget.longitude.toStringAsFixed(4),
      'hourly': 'temperature_2m,precipitation_probability,weather_code',
      'start_date': _date,
      'end_date': _date,
      'timezone': 'Asia/Seoul',
      'temperature_unit': 'celsius',
    });
    final response = await http.get(uri).timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw Exception('날씨 정보를 불러오지 못했습니다.');
    }
    final data = jsonDecode(response.body);
    if (data is! Map<String, dynamic>) return null;
    return VisitWeather.fromResponse(data, date: _date, time: widget.time);
  }

  Future<void> _openAttribution() async {
    await launchUrl(Uri.https('open-meteo.com'),
        mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<VisitWeather?>(
      future: forecast,
      builder: (context, snapshot) {
        final forecast = snapshot.data;
        final unavailable = !snapshot.hasData && !snapshot.hasError;
        return Card(
          margin: const EdgeInsets.only(top: 18),
          color: const Color(0xfffff8ef),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.wb_cloudy_outlined,
                      color: Color(0xff8a6846)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${widget.area} 일대 · ${widget.time} 예보',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                ]),
                const SizedBox(height: 12),
                if (snapshot.hasError)
                  const Text('날씨 정보를 가져오지 못했어요. 잠시 후 다시 확인해 주세요.'),
                if (unavailable)
                  const Text('방문일이 가까워지면 시간대별 예보를 확인할 수 있어요. (최대 16일)'),
                if (snapshot.hasData && forecast == null)
                  const Text('선택한 시간대의 예보를 찾을 수 없어요.'),
                if (forecast != null) ...[
                  Row(children: [
                    Icon(forecast.icon,
                        color: const Color(0xff8a6846), size: 30),
                    const SizedBox(width: 10),
                    Text('${forecast.temperature}°C · ${forecast.description}',
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    Text('강수 ${forecast.rainChance}%',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 8),
                  Text(forecast.visitTip),
                ],
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _openAttribution,
                    style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        foregroundColor: Colors.black54),
                    child: const Text('Weather data by Open-Meteo',
                        style: TextStyle(fontSize: 11)),
                  ),
                ),
                const Text('동네 기준 참고 예보이며 현지 날씨와 다를 수 있습니다.',
                    style: TextStyle(fontSize: 11, color: Colors.black54)),
              ],
            ),
          ),
        );
      });
}
