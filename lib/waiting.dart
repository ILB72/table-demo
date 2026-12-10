import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'role_tutorial.dart';

const _accent = Color(0xfff05a47);
const supabaseUrl = String.fromEnvironment('SUPABASE_URL',
    defaultValue: 'https://mqxrihugkynswnlkebvw.supabase.co');
const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_0Qt2iDdqhD29VGx4Jo3J3w_1_lXDwSW');
bool waitingReady = false;

Future<void> initWaiting() async {
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  waitingReady = true;
}

String _requestId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 15) | 64;
  b[8] = (b[8] & 63) | 128;
  final h = b.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
}

class WaitingApi {
  SupabaseClient get client => Supabase.instance.client;
  Future<void>? _signing;
  Future<void> identity() async {
    if (client.auth.currentUser != null) return;
    _signing ??= client.auth.signInAnonymously().then((_) {});
    try {
      await _signing;
    } finally {
      _signing = null;
    }
  }

  Future<Map<String, dynamic>> summary(int store) async =>
      Map<String, dynamic>.from(await client
          .rpc('wait_store_summary', params: {'p_store': store}) as Map);
  Future<void> join(
      int store, int people, String channel, String request) async {
    await identity();
    await client.rpc('wait_join', params: {
      'p_store': store,
      'p_people': people,
      'p_channel': channel,
      'p_request': request
    });
  }

  Future<void> visit(int store, int people, String request, String visitDate,
      String visitTime) async {
    await identity();
    await client.rpc('visit_request', params: {
      'p_store': store,
      'p_people': people,
      'p_request': request,
      'p_visit_date': visitDate,
      'p_visit_time': visitTime
    });
  }

  Future<List<Map<String, dynamic>>> visits() async {
    await identity();
    return _list(await client.rpc('visit_mine'));
  }

  Future<void> cancelVisit(String id) async =>
      client.rpc('visit_cancel', params: {'p_id': id});
  Future<List<Map<String, dynamic>>> visitRequests(int store) async =>
      _list(await client.rpc('visit_manager_list', params: {'p_store': store}));
  Future<void> visitAction(int store, String id, String action) async =>
      client.rpc('visit_manager_action',
          params: {'p_store': store, 'p_id': id, 'p_action': action});

  Future<List<Map<String, dynamic>>> mine() async {
    await identity();
    return _list(await client.rpc('wait_my_tickets'));
  }

  Future<void> myAction(String id, String action) async => client
      .rpc('wait_my_action', params: {'p_ticket': id, 'p_action': action});
  Future<List<Map<String, dynamic>>> stores() async =>
      _list(await client.rpc('wait_manager_stores'));
  Future<List<Map<String, dynamic>>> list(int store) async =>
      _list(await client.rpc('wait_manager_list', params: {'p_store': store}));
  Future<void> managerAction(int store, String id, String action) async =>
      client.rpc('wait_manager_action',
          params: {'p_store': store, 'p_ticket': id, 'p_action': action});
  Future<void> settings(int store, bool accepting, bool remoteOpen) async =>
      client.rpc('wait_manager_settings', params: {
        'p_store': store,
        'p_accepting': accepting,
        'p_remote_open': remoteOpen
      });
  Future<void> visitScheduleSettings(
          int store, String openTime, String closeTime, int intervalMinutes) =>
      client.rpc('visit_manager_schedule', params: {
        'p_store': store,
        'p_open_time': openTime,
        'p_close_time': closeTime,
        'p_slot_minutes': intervalMinutes
      });
  List<Map<String, dynamic>> _list(dynamic v) =>
      (v as List).map((x) => Map<String, dynamic>.from(x as Map)).toList();
}

final waitingApi = WaitingApi();
String waitingError(Object e) {
  if (e is PostgrestException) return e.message;
  if (e is AuthException) return '인증에 실패했습니다. 로그인 정보와 연결 상태를 확인해 주세요.';
  return '연결하지 못했습니다. 잠시 후 다시 시도해 주세요.';
}

String _status(String? value) => switch (value) {
      'waiting' => '대기 중',
      'called' => '입장 호출',
      'seated' => '입장 완료',
      'cancelled' => '취소됨',
      _ => '확인 중'
    };

String _visitSchedule(Map<String, dynamic> request) {
  final date = request['visit_date'] as String?;
  final time = request['visit_time'] as String?;
  if (date == null || time == null) return '방문 희망 일정 미정';
  return '$date $time';
}

int _clockMinute(String value) {
  final parts = value.split(':').map(int.parse).toList();
  return parts[0] * 60 + parts[1];
}

String _clockLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';

List<String> buildVisitSlots({
  required String openTime,
  required String closeTime,
  required int intervalMinutes,
  required DateTime visitDate,
  DateTime? now,
}) {
  if (![15, 30, 60].contains(intervalMinutes)) return [];
  final open = _clockMinute(openTime);
  final close = _clockMinute(closeTime);
  if (close <= open) return [];
  final current = now ?? DateTime.now();
  final isToday = DateUtils.isSameDay(current, visitDate);
  final currentMinute = current.hour * 60 + current.minute;
  return [
    for (var minute = open; minute < close; minute += intervalMinutes)
      if (!isToday || minute > currentMinute) _clockLabel(minute)
  ];
}

class WaitingDetailButton extends StatefulWidget {
  final int storeId;
  final String storeName;
  const WaitingDetailButton(
      {super.key, required this.storeId, required this.storeName});
  @override
  State<WaitingDetailButton> createState() => _WaitingDetailButtonState();
}

class _WaitingDetailButtonState extends State<WaitingDetailButton> {
  Map<String, dynamic>? summary;
  bool failed = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!waitingReady) {
      if (mounted) setState(() => failed = true);
      return;
    }
    try {
      final result = await waitingApi.summary(widget.storeId);
      if (mounted)
        setState(() {
          summary = result;
          failed = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          summary = null;
          failed = true;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = summary != null &&
        summary!['accepting'] == true &&
        summary!['remote_open'] == true;
    final count = (summary?['waiting_count'] as num?)?.toInt() ?? 0;
    final visitOpen = summary != null &&
        summary!['accepting'] == true &&
        summary!['remote_open'] == false &&
        count == 0;
    final label = failed
        ? '상태 다시 확인'
        : summary == null
            ? '대기 상태 확인 중'
            : visitOpen
                ? '방문 신청'
                : !open
                    ? '접수 마감'
                    : count == 0
                        ? '대기 접수 · 첫 순서'
                        : '웨이팅 접수 · $count팀 대기';
    return OutlinedButton(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(16)),
      onPressed: failed
          ? _load
          : !open && !visitOpen
              ? null
              : () async {
                  await Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => WaitingJoinPage(
                              storeId: widget.storeId,
                              storeName: widget.storeName,
                              channel: visitOpen ? 'visit' : 'remote')));
                  await _load();
                },
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

class StoreVisitHours extends StatefulWidget {
  final int storeId;
  const StoreVisitHours({super.key, required this.storeId});

  @override
  State<StoreVisitHours> createState() => _StoreVisitHoursState();
}

class _StoreVisitHoursState extends State<StoreVisitHours> {
  late Future<Map<String, dynamic>> schedule;

  @override
  void initState() {
    super.initState();
    schedule = waitingApi.summary(widget.storeId);
  }

  @override
  void didUpdateWidget(covariant StoreVisitHours oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeId != widget.storeId) {
      schedule = waitingApi.summary(widget.storeId);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
      future: schedule,
      builder: (context, snapshot) => Text(
          snapshot.hasData
              ? '매일 ${snapshot.data!['visit_open_time']} - ${snapshot.data!['visit_close_time']}'
              : snapshot.hasError
                  ? '영업시간 정보를 불러오지 못했습니다.'
                  : '영업시간 확인 중…',
          style: const TextStyle(height: 1.8)));
}

class WaitingJoinPage extends StatefulWidget {
  final int storeId;
  final String storeName;
  final String channel;
  const WaitingJoinPage(
      {super.key,
      required this.storeId,
      required this.storeName,
      this.channel = 'remote'});
  @override
  State<WaitingJoinPage> createState() => _WaitingJoinPageState();
}

class _WaitingJoinPageState extends State<WaitingJoinPage> {
  int people = 2;
  bool busy = false;
  Map<String, dynamic>? summary;
  String? error;
  DateTime visitDate =
      DateUtils.dateOnly(DateTime.now().add(const Duration(days: 1)));
  String? visitTime;
  late final String requestId = _requestId();

  String get _visitDateValue =>
      '${visitDate.year.toString().padLeft(4, '0')}-${visitDate.month.toString().padLeft(2, '0')}-${visitDate.day.toString().padLeft(2, '0')}';

  String get _visitDateLabel {
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    return '${visitDate.year}년 ${visitDate.month}월 ${visitDate.day}일 (${weekdays[visitDate.weekday - 1]})';
  }

  List<String> get _availableVisitSlots {
    final settings = summary;
    if (settings == null) return [];
    return buildVisitSlots(
      openTime: settings['visit_open_time'] as String,
      closeTime: settings['visit_close_time'] as String,
      intervalMinutes: (settings['visit_slot_minutes'] as num).toInt(),
      visitDate: visitDate,
    );
  }

  Future<void> _chooseVisitDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: visitDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      helpText: '방문 희망 날짜 선택',
      cancelText: '닫기',
      confirmText: '선택',
    );
    if (selected == null || !mounted) return;
    setState(() {
      visitDate = DateUtils.dateOnly(selected);
      if (!_availableVisitSlots.contains(visitTime)) visitTime = null;
    });
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!waitingReady) {
      setState(() => error = '웨이팅 서버에 연결하지 못했습니다.');
      return;
    }
    try {
      final s = await waitingApi.summary(widget.storeId);
      if (mounted)
        setState(() {
          summary = s;
          error = null;
        });
    } catch (e) {
      if (mounted) setState(() => error = waitingError(e));
    }
  }

  Future<void> _join() async {
    if (widget.channel == 'visit' && visitTime == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('방문 희망 시간을 선택해 주세요.')));
      return;
    }
    setState(() => busy = true);
    try {
      if (widget.channel == 'visit') {
        await waitingApi.visit(
            widget.storeId, people, requestId, _visitDateValue, visitTime!);
      } else {
        await waitingApi.join(
            widget.storeId, people, widget.channel, requestId);
      }
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
                  title: Text(
                      widget.channel == 'visit' ? '방문 신청을 보냈어요' : '웨이팅이 접수됐어요'),
                  content: Text(widget.channel == 'visit'
                      ? '희망 일정: $_visitDateValue $visitTime\n매장의 수락 전에는 방문이 확정되지 않습니다. 현재 시범 매장에는 관리자가 연결되지 않아 수락되지 않습니다.'
                      : '내 웨이팅에서 순서를 확인할 수 있어요. 이 데모는 실제 식당에 전달되지 않습니다.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('확인'))
                  ]));
      if (mounted)
        Navigator.pushReplacement(context,
            MaterialPageRoute(builder: (_) => const WaitingTicketsPage()));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remote = widget.channel == 'remote';
    final visit = widget.channel == 'visit';
    final open = summary != null &&
        summary!['accepting'] == true &&
        (visit
            ? summary!['remote_open'] == false && summary!['waiting_count'] == 0
            : (!remote || summary!['remote_open'] == true));
    final visitSlots = _availableVisitSlots;
    return Scaffold(
        appBar: AppBar(
            title: Text(visit
                ? '방문 신청'
                : remote
                    ? '원격 웨이팅'
                    : '현장 웨이팅')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          Text(widget.storeName,
              style:
                  const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(error ??
              (summary == null
                  ? '접수 상태 확인 중…'
                  : open
                      ? (visit
                          ? '대기 팀 없음 · 매장 수락 후 방문이 확정됩니다'
                          : summary!['waiting_count'] == 0
                              ? '대기 접수 중 · 첫 번째 대기'
                              : '현재 ${summary!['waiting_count']}팀 대기 중')
                      : '현재 접수가 중지되어 있어요')),
          if (error != null)
            TextButton(onPressed: _load, child: const Text('다시 확인')),
          const Divider(height: 42),
          if (visit) ...[
            const Text('방문 희망 날짜',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Card(
                color: Colors.white,
                child: ListTile(
                  onTap: busy ? null : _chooseVisitDate,
                  leading: const Icon(Icons.calendar_month, color: _accent),
                  title: Text(_visitDateLabel),
                  subtitle: const Text('오늘부터 90일 이내 선택 가능'),
                  trailing: const Icon(Icons.chevron_right),
                )),
            const SizedBox(height: 16),
            const Text('방문 희망 시간',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (summary != null)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                      '매장 설정 · ${summary!['visit_open_time']}–${summary!['visit_close_time']} · ${summary!['visit_slot_minutes']}분 간격',
                      style: const TextStyle(color: Colors.black54))),
            if (summary == null)
              const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text('매장에서 설정한 신청 시간을 불러오는 중…',
                      style: TextStyle(color: Colors.black54))),
            Wrap(
                spacing: 8,
                runSpacing: 4,
                children: visitSlots
                    .map((slot) => ChoiceChip(
                        label: Text(slot),
                        selected: visitTime == slot,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => visitTime = slot)))
                    .toList()),
            if (visitSlots.isEmpty && summary != null)
              const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('이 날짜에는 신청할 수 있는 시간이 없습니다. 다른 날짜를 선택해 주세요.',
                      style: TextStyle(color: Colors.black54))),
            const SizedBox(height: 20),
            const Text('선택한 일정은 매장에 전달되며, 매장이 수락해야 방문이 확정됩니다.',
                style: TextStyle(color: Colors.black54, height: 1.5)),
            const Divider(height: 36),
          ],
          const Text('방문 인원',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Row(children: [
            IconButton(
                onPressed:
                    people > 1 && !busy ? () => setState(() => people--) : null,
                icon: const Icon(Icons.remove_circle_outline)),
            Text('$people명', style: const TextStyle(fontSize: 18)),
            IconButton(
                onPressed:
                    people < 8 && !busy ? () => setState(() => people++) : null,
                icon: const Icon(Icons.add_circle_outline))
          ]),
          const SizedBox(height: 24),
          if (visit)
            const Text('시범 매장에 관리자가 아직 연결되지 않아 신청은 수락되지 않습니다.',
                style: TextStyle(color: Colors.black54)),
          const Text('시범 대기열입니다. 실제 식당과 연결되지 않으며 별도의 호출 알림은 발송되지 않습니다.',
              style: TextStyle(color: Colors.black54, height: 1.5)),
          const SizedBox(height: 12),
          const Text(
              '대기표는 이 기기의 브라우저에 연결됩니다. 데이터를 삭제하거나 다른 기기로 이동하면 다시 확인할 수 없습니다.',
              style: TextStyle(color: Colors.black54, height: 1.5))
        ]),
        bottomNavigationBar: SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        padding: const EdgeInsets.all(16)),
                    onPressed: open &&
                            !busy &&
                            (!visit ||
                                (visitTime != null &&
                                    visitSlots.contains(visitTime)))
                        ? _join
                        : null,
                    child: Text(busy
                        ? '접수 중…'
                        : visit
                            ? '방문 신청하기'
                            : '웨이팅 등록하기')))));
  }
}

class WaitingTicketsPage extends StatefulWidget {
  const WaitingTicketsPage({super.key});
  @override
  State<WaitingTicketsPage> createState() => _WaitingTicketsPageState();
}

class _WaitingTicketsPageState extends State<WaitingTicketsPage> {
  Timer? timer;
  bool loading = true, busy = false, refreshing = false;
  String? error;
  List<Map<String, dynamic>> tickets = [], visits = [];
  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (refreshing) return;
    refreshing = true;
    try {
      if (!waitingReady) throw StateError('offline');
      final data = await waitingApi.mine();
      final v = await waitingApi.visits();
      if (mounted)
        setState(() {
          tickets = data;
          visits = v;
          error = null;
          loading = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = waitingError(e);
          loading = false;
        });
    } finally {
      refreshing = false;
    }
  }

  Future<void> _act(Map<String, dynamic> t, String action) async {
    if (busy) return;
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
                title: Text(action == 'cancel'
                    ? '웨이팅을 취소할까요?'
                    : action == 'yield'
                        ? '다음 팀에 한 칸 양보할까요?'
                        : '순서를 마지막으로 미룰까요?'),
                content: Text(action == 'cancel'
                    ? '취소하면 대기에서 빠집니다.'
                    : action == 'yield'
                        ? '바로 뒤에 기다리는 팀과 순서를 맞바꿉니다. 내 대기 번호는 그대로예요.'
                        : '내 순서를 대기 줄 맨 뒤로 옮깁니다. 최대 3회까지 이용할 수 있어요.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('돌아가기')),
                  TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(action == 'yield'
                          ? '한 팀 양보'
                          : action == 'cancel'
                              ? '취소하기'
                              : '맨 뒤로 미루기'))
                ]));
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    try {
      await waitingApi.myAction(t['id'] as String, action);
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('내 웨이팅'), actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh))
      ]),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(error!),
                  TextButton(onPressed: _load, child: const Text('다시 시도'))
                ]))
              : tickets.isEmpty && visits.isEmpty
                  ? const Center(child: Text('아직 웨이팅 내역이 없습니다'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            const Text('8초마다 상태를 확인합니다. 앱을 닫으면 호출 알림은 오지 않습니다.',
                                style: TextStyle(color: Colors.black54)),
                            const SizedBox(height: 12),
                            ...visits.map((v) => Card(
                                    child: ListTile(
                                  title: Text('${v['store_name']} · 방문 신청'),
                                  subtitle: Text(
                                      '${_visitSchedule(v)} · ${v['people']}명\n${switch (v['status']) {
                                    'pending' => '매장 수락 대기',
                                    'accepted' => '매장 수락 · 방문 확정',
                                    'declined' => '매장 거절',
                                    _ => '취소됨'
                                  }}'),
                                  trailing: v['status'] != 'pending'
                                      ? null
                                      : TextButton(
                                          onPressed: busy
                                              ? null
                                              : () async {
                                                  setState(() => busy = true);
                                                  try {
                                                    await waitingApi
                                                        .cancelVisit(
                                                            v['id'] as String);
                                                    await _load();
                                                  } catch (e) {
                                                    if (mounted)
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(SnackBar(
                                                              content: Text(
                                                                  waitingError(
                                                                      e))));
                                                  } finally {
                                                    if (mounted)
                                                      setState(
                                                          () => busy = false);
                                                  }
                                                },
                                          child: const Text('취소')),
                                ))),
                            ...tickets.map((t) {
                              final state = t['status'] as String;
                              final active =
                                  state == 'waiting' || state == 'called';
                              return Card(
                                  color: Colors.white,
                                  child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                                '${t['store_name']} · ${t['number']}번',
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 19)),
                                            const SizedBox(height: 6),
                                            Text(
                                                '${_status(state)} · ${t['people']}명 · ${t['channel'] == 'remote' ? '원격' : '현장'}'),
                                            if (state == 'waiting')
                                              Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text('앞에 ${t['ahead']}팀',
                                                        style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: _accent)),
                                                    if ((t['ahead'] as num?)
                                                            ?.toInt() !=
                                                        0)
                                                      Text(
                                                          '약 ${t['eta_low_minutes'] ?? 0}–${t['eta_high_minutes'] ?? 0}분 · 팀당 평균 대기 기준의 참고치',
                                                          style: const TextStyle(
                                                              fontSize: 12,
                                                              color: Colors
                                                                  .black54)),
                                                    if ((t['ahead'] as num?)
                                                            ?.toInt() ==
                                                        0)
                                                      const Text('곧 내 차례예요',
                                                          style: TextStyle(
                                                              fontSize: 13,
                                                              color: Colors
                                                                  .black54)),
                                                  ]),
                                            if (state == 'called')
                                              const Text('매장에서 입장을 호출했어요.',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: _accent)),
                                            if (active)
                                              Wrap(children: [
                                                if (state == 'waiting')
                                                  TextButton(
                                                      onPressed: busy
                                                          ? null
                                                          : () => _act(
                                                              t, 'postpone'),
                                                      child: Text(
                                                          '순서 미루기 (${t['postpone_count']}/3)')),
                                                if (state == 'waiting' &&
                                                    t['can_yield'] == true)
                                                  TextButton.icon(
                                                    onPressed: busy
                                                        ? null
                                                        : () =>
                                                            _act(t, 'yield'),
                                                    icon: const Icon(
                                                        Icons.swap_vert,
                                                        size: 18),
                                                    label: const Text(
                                                        '다음 팀에 한 칸 양보'),
                                                  ),
                                                TextButton(
                                                    onPressed: busy
                                                        ? null
                                                        : () =>
                                                            _act(t, 'cancel'),
                                                    child: const Text('취소'))
                                              ])
                                          ])));
                            })
                          ])));
}

class VisitScheduleEditor extends StatefulWidget {
  final Map<String, dynamic> shop;
  final bool saving;
  final Future<void> Function(String openTime, String closeTime, int interval)
      onSave;

  const VisitScheduleEditor({
    super.key,
    required this.shop,
    required this.saving,
    required this.onSave,
  });

  @override
  State<VisitScheduleEditor> createState() => _VisitScheduleEditorState();
}

class _VisitScheduleEditorState extends State<VisitScheduleEditor> {
  late TimeOfDay openTime;
  late TimeOfDay closeTime;
  late int interval;

  TimeOfDay _parseTime(String value) {
    final parts = value.split(':').map(int.parse).toList();
    return TimeOfDay(hour: parts[0], minute: parts[1]);
  }

  int _minutes(TimeOfDay value) => value.hour * 60 + value.minute;

  String _value(TimeOfDay value) =>
      '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

  void _readShopSchedule() {
    openTime = _parseTime(widget.shop['visit_open_time'] as String);
    closeTime = _parseTime(widget.shop['visit_close_time'] as String);
    interval = (widget.shop['visit_slot_minutes'] as num).toInt();
  }

  @override
  void initState() {
    super.initState();
    _readShopSchedule();
  }

  @override
  void didUpdateWidget(covariant VisitScheduleEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shop['id'] != widget.shop['id'] ||
        oldWidget.shop['visit_open_time'] != widget.shop['visit_open_time'] ||
        oldWidget.shop['visit_close_time'] != widget.shop['visit_close_time'] ||
        oldWidget.shop['visit_slot_minutes'] !=
            widget.shop['visit_slot_minutes']) {
      _readShopSchedule();
    }
  }

  Future<void> _chooseTime({required bool opening}) async {
    final value = await showTimePicker(
      context: context,
      initialTime: opening ? openTime : closeTime,
      helpText: opening ? '방문 신청 시작 시간' : '방문 신청 마감 시간',
      cancelText: '닫기',
      confirmText: '선택',
    );
    if (value == null || !mounted) return;
    setState(() {
      if (opening) {
        openTime = value;
      } else {
        closeTime = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final valid = _minutes(closeTime) - _minutes(openTime) >= interval;
    return Card(
        color: Colors.white,
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('방문 신청 시간 설정',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text('매일 신청받을 시간과 시간 간격을 정해 주세요.',
                  style: TextStyle(color: Colors.black54)),
              const SizedBox(height: 12),
              Row(children: [
                const Expanded(child: Text('신청 시작')),
                OutlinedButton.icon(
                    onPressed:
                        widget.saving ? null : () => _chooseTime(opening: true),
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(_clockLabel(_minutes(openTime))))
              ]),
              Row(children: [
                const Expanded(child: Text('신청 마감')),
                OutlinedButton.icon(
                    onPressed: widget.saving
                        ? null
                        : () => _chooseTime(opening: false),
                    icon: const Icon(Icons.schedule, size: 18),
                    label: Text(_clockLabel(_minutes(closeTime))))
              ]),
              Row(children: [
                const Expanded(child: Text('신청 간격')),
                DropdownButton<int>(
                    value: interval,
                    items: const [15, 30, 60]
                        .map((minutes) => DropdownMenuItem(
                            value: minutes, child: Text('$minutes분')))
                        .toList(),
                    onChanged: widget.saving
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => interval = value);
                            }
                          })
              ]),
              if (!valid)
                const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('시작과 마감 사이가 선택 간격보다 길어야 합니다.',
                        style: TextStyle(color: Colors.red))),
              Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                      onPressed: widget.saving || !valid
                          ? null
                          : () => widget.onSave(
                              _value(openTime), _value(closeTime), interval),
                      icon: widget.saving
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.save_outlined, size: 18),
                      label: const Text('시간 저장')))
            ])));
  }
}

class WaitingManagerPage extends StatefulWidget {
  const WaitingManagerPage({super.key});
  @override
  State<WaitingManagerPage> createState() => _WaitingManagerPageState();
}

class _WaitingManagerPageState extends State<WaitingManagerPage> {
  final email = TextEditingController(), password = TextEditingController();
  bool busy = false, loading = true, refreshing = false;
  String? error;
  List<Map<String, dynamic>> shops = [], tickets = [], visits = [];
  int? selected;
  Timer? timer;
  bool _tutorialOpened = false;
  @override
  void initState() {
    super.initState();
    _load();
    timer = Timer.periodic(const Duration(seconds: 8), (_) => _load());
  }

  @override
  void dispose() {
    timer?.cancel();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (refreshing) return;
    refreshing = true;
    try {
      if (!waitingReady) throw StateError('offline');
      if (waitingApi.client.auth.currentUser == null) {
        if (mounted)
          setState(() {
            loading = false;
            shops = [];
          });
        return;
      }
      final ss = await waitingApi.stores();
      int? id = selected;
      if (!ss.any((x) => x['id'] == id))
        id = ss.isEmpty ? null : ss.first['id'] as int?;
      final ts =
          id == null ? <Map<String, dynamic>>[] : await waitingApi.list(id);
      final vs = id == null
          ? <Map<String, dynamic>>[]
          : await waitingApi.visitRequests(id);
      if (mounted)
        setState(() {
          visits = vs;
          shops = ss;
          selected = id;
          tickets = ts;
          error = null;
          loading = false;
        });
      if (mounted && ss.isNotEmpty && !_tutorialOpened) {
        _tutorialOpened = true;
        await showFirstRunTutorial(context, FirstRunRole.restaurant);
      }
    } catch (e) {
      if (mounted)
        setState(() {
          error = waitingError(e);
          loading = false;
        });
    } finally {
      refreshing = false;
    }
  }

  Future<void> _login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty) return;
    setState(() => busy = true);
    try {
      await waitingApi.client.auth.signInWithPassword(
          email: email.text.trim(), password: password.text);
      password.clear();
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _logout() async {
    await waitingApi.client.auth.signOut();
    if (mounted)
      setState(() {
        shops = [];
        tickets = [];
        selected = null;
      });
  }

  Future<void> _action(Map<String, dynamic> t, String action) async {
    if (busy || selected == null) return;
    setState(() => busy = true);
    try {
      await waitingApi.managerAction(selected!, t['id'] as String, action);
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _settings(bool accept, bool remote) async {
    if (busy || selected == null) return;
    setState(() => busy = true);
    try {
      await waitingApi.settings(selected!, accept, remote);
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _scheduleSettings(
      String openTime, String closeTime, int intervalMinutes) async {
    if (busy || selected == null) return;
    setState(() => busy = true);
    try {
      await waitingApi.visitScheduleSettings(
          selected!, openTime, closeTime, intervalMinutes);
      await _load();
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('방문 신청 시간이 저장됐어요.')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isManager = shops.isNotEmpty;
    final s = isManager
        ? shops.firstWhere((x) => x['id'] == selected,
            orElse: () => shops.first)
        : null;
    return Scaffold(
        appBar: AppBar(title: const Text('식당 운영 센터'), actions: [
          if (isManager)
            IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
          if (isManager)
            TextButton(onPressed: _logout, child: const Text('로그아웃'))
        ]),
        body: loading
            ? const Center(child: CircularProgressIndicator())
            : !waitingReady
                ? const Center(child: Text('웨이팅 서버에 연결하지 못했습니다.'))
                : !isManager
                    ? ListView(padding: const EdgeInsets.all(20), children: [
                        const Text('매장 관리자 로그인',
                            style: TextStyle(
                                fontSize: 22, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        const Text('관리자 권한이 부여된 계정으로 로그인해 주세요.'),
                        const SizedBox(height: 16),
                        TextField(
                            controller: email,
                            keyboardType: TextInputType.emailAddress,
                            decoration:
                                const InputDecoration(labelText: '이메일')),
                        TextField(
                            controller: password,
                            obscureText: true,
                            decoration:
                                const InputDecoration(labelText: '비밀번호')),
                        const SizedBox(height: 20),
                        FilledButton(
                            onPressed: busy ? null : _login,
                            child: const Text('로그인')),
                        if (error != null) Text(error!),
                        if (waitingApi.client.auth.currentUser != null &&
                            !waitingApi.client.auth.currentUser!.isAnonymous)
                          const Text('이 계정에는 매장 관리자 권한이 없습니다.'),
                        const SizedBox(height: 14),
                        const Text(
                            '관리자 로그인은 이 기기의 고객 세션을 교체합니다. 고객 대기표는 별도 기기에서 사용해 주세요.',
                            style: TextStyle(color: Colors.black54))
                      ])
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              DropdownButton<int>(
                                  value: selected,
                                  isExpanded: true,
                                  items: shops
                                      .map((x) => DropdownMenuItem<int>(
                                          value: x['id'] as int,
                                          child: Text(x['name'] as String)))
                                      .toList(),
                                  onChanged: (v) {
                                    setState(() => selected = v);
                                    _load();
                                  }),
                              SwitchListTile(
                                  title: const Text('현장 접수'),
                                  value: s!['accepting'] == true,
                                  onChanged: busy
                                      ? null
                                      : (v) => _settings(
                                          v, s['remote_open'] == true)),
                              SwitchListTile(
                                  title: const Text('원격 웨이팅 접수'),
                                  subtitle: const Text(
                                      '웨이팅을 받을 때 켜고, 접수를 중단할 때 꺼 주세요.'),
                                  value: s['remote_open'] == true,
                                  onChanged: busy
                                      ? null
                                      : (v) =>
                                          _settings(s['accepting'] == true, v)),
                              VisitScheduleEditor(
                                  key: ValueKey(s['id']),
                                  shop: s,
                                  saving: busy,
                                  onSave: _scheduleSettings),
                              FilledButton.tonal(
                                  onPressed: s['accepting'] == true
                                      ? () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) => WaitingJoinPage(
                                                  storeId: selected!,
                                                  storeName:
                                                      s['name'] as String,
                                                  channel: 'onsite')))
                                      : null,
                                  child: const Text('현장 접수 화면 열기')),
                              const SizedBox(height: 18),
                              const Text('방문 신청',
                                  style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold)),
                              if (visits.isEmpty)
                                const Text('수락을 기다리는 신청이 없습니다.'),
                              ...visits.map((v) => ListTile(
                                    title: Text(
                                        '${_visitSchedule(v)} · ${v['people']}명 방문 신청'),
                                    subtitle: const Text(
                                        '요청 일정입니다. 수락 전에는 방문이 확정되지 않습니다.'),
                                    trailing: Wrap(
                                        children: ['accept', 'decline']
                                            .map((action) => TextButton(
                                                onPressed: busy
                                                    ? null
                                                    : () async {
                                                        setState(
                                                            () => busy = true);
                                                        try {
                                                          await waitingApi
                                                              .visitAction(
                                                                  selected!,
                                                                  v['id']
                                                                      as String,
                                                                  action);
                                                          await _load();
                                                        } catch (e) {
                                                          if (mounted)
                                                            ScaffoldMessenger
                                                                    .of(context)
                                                                .showSnackBar(SnackBar(
                                                                    content: Text(
                                                                        waitingError(
                                                                            e))));
                                                        } finally {
                                                          if (mounted)
                                                            setState(() =>
                                                                busy = false);
                                                        }
                                                      },
                                                child: Text(action == 'accept'
                                                    ? '수락'
                                                    : '거절')))
                                            .toList()),
                                  )),
                              const SizedBox(height: 20),
                              const Text('최근 24시간 대기 내역',
                                  style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold)),
                              if (error != null) Text(error!),
                              if (tickets.isEmpty)
                                const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text('아직 대기 내역이 없습니다.')),
                              ...tickets.map((t) {
                                final state = t['status'] as String;
                                return Card(
                                    color: Colors.white,
                                    child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                  '${t['number']}번 · ${t['people']}명 · ${t['channel'] == 'remote' ? '원격' : '현장'}',
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 17)),
                                              Text(
                                                  '${_status(state)} · 호출 ${t['calls']}회'),
                                              Wrap(spacing: 4, children: [
                                                if (state == 'waiting' ||
                                                    state == 'called')
                                                  TextButton(
                                                      onPressed: busy
                                                          ? null
                                                          : () => _action(
                                                              t, 'call'),
                                                      child: Text(
                                                          state == 'called'
                                                              ? '재호출'
                                                              : '호출')),
                                                if (state == 'waiting' ||
                                                    state == 'called')
                                                  TextButton(
                                                      onPressed: busy
                                                          ? null
                                                          : () => _action(
                                                              t, 'seat'),
                                                      child: const Text('입장')),
                                                if (state == 'waiting' ||
                                                    state == 'called')
                                                  TextButton(
                                                      onPressed: busy
                                                          ? null
                                                          : () => _action(
                                                              t, 'cancel'),
                                                      child: const Text('취소')),
                                                if (state == 'seated' ||
                                                    state == 'cancelled')
                                                  TextButton(
                                                      onPressed: busy
                                                          ? null
                                                          : () => _action(
                                                              t, 'restore'),
                                                      child:
                                                          const Text('대기로 복귀'))
                                              ])
                                            ])));
                              })
                            ])));
  }
}
