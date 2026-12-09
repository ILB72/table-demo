import 'package:flutter/material.dart';
import 'catalog.dart';
import 'role_tutorial.dart';
import 'waiting.dart' show waitingApi, waitingReady;

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final Map<int, Map<String, dynamic>> states = {};
  bool loading = true;
  String filter = '전체';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showFirstRunTutorial(context, FirstRunRole.platformAdmin);
    });
    _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() => loading = true);
    if (waitingReady) {
      final results = await Future.wait(restaurants.map((r) async {
        try {
          return MapEntry(r.id, await waitingApi.summary(r.id));
        } catch (_) {
          return null;
        }
      }));
      if (!mounted) return;
      setState(() {
        states
          ..clear()
          ..addEntries(
              results.whereType<MapEntry<int, Map<String, dynamic>>>());
        loading = false;
      });
    } else if (mounted) {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = restaurants.where((r) {
      final state = states[r.id];
      return filter == '전체' ||
          (filter == '운영 중' && state?['accepting'] == true) ||
          (filter == '운영 종료' && state?['accepting'] != true);
    }).toList();
    final queueCount = states.values.fold<int>(
        0, (sum, s) => sum + ((s['waiting_count'] as num?)?.toInt() ?? 0));
    final acceptingCount =
        states.values.where((s) => s['accepting'] == true).length;
    return Scaffold(
      backgroundColor: const Color(0xfff7f7f8),
      appBar: AppBar(
        title: const Text('플랫폼 운영'),
        actions: [
          IconButton(
              tooltip: '새로고침',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh))
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                      colors: [Color(0xff382d31), Color(0xff68474c)]),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(children: [
                        Icon(Icons.space_dashboard_outlined,
                            color: Colors.white70),
                        SizedBox(width: 8),
                        Text('OPERATIONS',
                            style: TextStyle(
                                color: Colors.white70,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.bold)),
                      ]),
                      const SizedBox(height: 18),
                      const Text('오늘의 운영 현황',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text(
                          loading
                              ? '매장 상태를 불러오고 있어요'
                              : '연결된 샘플 매장 ${states.length}곳',
                          style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 20),
                      Row(children: [
                        _metric('대기 팀', '$queueCount'),
                        const SizedBox(width: 24),
                        _metric('접수 중', '$acceptingCount곳'),
                      ]),
                    ]),
              ),
              const SizedBox(height: 24),
              const Row(children: [
                Expanded(
                    child: Text('매장 모니터링',
                        style: TextStyle(
                            fontSize: 21, fontWeight: FontWeight.bold))),
                Text('읽기 전용',
                    style: TextStyle(color: Colors.black54, fontSize: 12)),
              ]),
              const SizedBox(height: 10),
              Wrap(
                  spacing: 8,
                  children: ['전체', '운영 중', '운영 종료']
                      .map((v) => ChoiceChip(
                            label: Text(v),
                            selected: filter == v,
                            onSelected: (_) => setState(() => filter = v),
                          ))
                      .toList()),
              const SizedBox(height: 12),
              if (!waitingReady)
                const Card(
                    child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('상태 서버에 연결하지 못해 예시 매장 목록을 표시합니다.'))),
              if (loading)
                const LinearProgressIndicator(minHeight: 2, color: coral),
              LayoutBuilder(builder: (context, constraints) {
                final columns = constraints.maxWidth >= 760 ? 2 : 1;
                final width =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: visible.map((r) {
                      final state = states[r.id];
                      final active = state?['accepting'] == true;
                      final remote = state?['remote_open'] == true;
                      final count = (state?['waiting_count'] as num?)?.toInt();
                      return SizedBox(
                          width: width,
                          child: Card(
                            margin: EdgeInsets.zero,
                            color: Colors.white,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => _showStore(
                                  r.name, r.area, active, remote, count),
                              child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(children: [
                                          Expanded(
                                              child: Text(r.name,
                                                  style: const TextStyle(
                                                      fontSize: 17,
                                                      fontWeight:
                                                          FontWeight.bold))),
                                          Icon(
                                              active
                                                  ? Icons.check_circle
                                                  : Icons.pause_circle,
                                              size: 18,
                                              color: active
                                                  ? Colors.green
                                                  : Colors.grey),
                                        ]),
                                        const SizedBox(height: 7),
                                        Text(
                                            '${r.area} · ${r.category} · ★ ${r.rating}',
                                            style: const TextStyle(
                                                color: Colors.black54,
                                                fontSize: 13)),
                                        const Divider(height: 22),
                                        Row(children: [
                                          Text(
                                              !active
                                                  ? '운영 종료'
                                                  : remote
                                                      ? '원격 접수 중'
                                                      : '원격 접수 마감',
                                              style: TextStyle(
                                                  color: active
                                                      ? Colors.green.shade700
                                                      : Colors.black54,
                                                  fontWeight: FontWeight.w600)),
                                          const Spacer(),
                                          Text(
                                              count == null
                                                  ? '상태 확인 중'
                                                  : '대기 $count팀',
                                              style: const TextStyle(
                                                  fontWeight: FontWeight.bold)),
                                        ]),
                                        const SizedBox(height: 5),
                                        const Align(
                                            alignment: Alignment.centerRight,
                                            child: Text('상세 보기  ›',
                                                style: TextStyle(
                                                    color: coral,
                                                    fontSize: 12))),
                                      ])),
                            ),
                          ));
                    }).toList());
              }),
              const SizedBox(height: 22),
              Card(
                  color: const Color(0xfffff3ef),
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.shield_outlined, color: coral),
                          SizedBox(width: 12),
                          Expanded(
                              child: Text(
                                  '운영 관리자 화면은 샘플 운영 지표를 확인하는 읽기 전용 데모입니다. 접수·호출 변경은 해당 식당 운영자 계정에서만 할 수 있습니다.',
                                  style: TextStyle(height: 1.45))),
                        ]),
                  )),
            ]),
      ),
    );
  }

  Widget _metric(String label, String value) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 22)),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: Colors.white70)),
      ]);

  Future<void> _showStore(
          String name, String area, bool active, bool remote, int? count) =>
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (context) => SafeArea(
            child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(
                    '$area · ${!active ? '운영 종료' : remote ? '원격 접수 중' : '원격 접수 마감'} · ${count == null ? '대기 상태 확인 필요' : '대기 $count팀'}'),
                const SizedBox(height: 16),
                const Text('운영 권한이 필요한 설정 변경은 이 화면에서 실행할 수 없습니다.',
                    style: TextStyle(color: Colors.black54)),
              ]),
        )),
      );
}
