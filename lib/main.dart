import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'waiting.dart';
import 'weather.dart';
import 'account.dart';
import 'role_tutorial.dart';
import 'admin_dashboard.dart';
import 'catalog.dart';
export 'catalog.dart' show restaurants, Restaurant, coral;

Future<void> _openKakaoMap(String address) async {
  final uri = Uri.https(
      'map.kakao.com', '/link/search/${Uri.encodeComponent(address.trim())}');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initWaiting();
  } catch (_) {
    waitingReady = false;
  }
  runApp(const TableApp());
}

class Store extends ChangeNotifier {
  Set<int> favorites = {};
  SharedPreferences? prefs;
  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    favorites =
        (prefs!.getStringList('favorites') ?? []).map(int.parse).toSet();
    notifyListeners();
  }

  Future<void> save() async {
    await prefs?.setStringList(
        'favorites', favorites.map((e) => '$e').toList());
    notifyListeners();
  }

  void toggle(int id) {
    favorites.contains(id) ? favorites.remove(id) : favorites.add(id);
    save();
  }
}

final store = Store();

class TableApp extends StatefulWidget {
  const TableApp({super.key});
  @override
  State<TableApp> createState() => _TableAppState();
}

class _TableAppState extends State<TableApp> {
  @override
  void initState() {
    super.initState();
    store.load();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '테이블 데모',
      theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: coral),
          scaffoldBackgroundColor: Colors.white),
      home: const Shell());
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  String query = '', category = '전체';
  @override
  void initState() {
    super.initState();
    _showTutorialOnce();
  }

  Future<void> _showTutorialOnce() async {
    await showFirstRunTutorial(context, FirstRunRole.customer);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
      builder: (context, layout) => AnimatedBuilder(
          animation: store,
          builder: (context, _) {
            final pages = [home(), search(), saved(), bookings(), profile()];
            final wide = layout.maxWidth >= 760;
            final destinations = const [
              NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: '홈'),
              NavigationDestination(icon: Icon(Icons.search), label: '검색'),
              NavigationDestination(
                  icon: Icon(Icons.favorite_border),
                  selectedIcon: Icon(Icons.favorite),
                  label: '찜'),
              NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined), label: '예약'),
              NavigationDestination(
                  icon: Icon(Icons.person_outline), label: '마이')
            ];
            final content = Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: IndexedStack(index: tab, children: pages)));
            if (wide)
              return Scaffold(
                  body: SafeArea(
                      child: Row(children: [
                Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: NavigationRail(
                        selectedIndex: tab,
                        onDestinationSelected: (v) => setState(() => tab = v),
                        labelType: layout.maxWidth > 1080
                            ? NavigationRailLabelType.all
                            : NavigationRailLabelType.selected,
                        destinations: destinations
                            .map((d) => NavigationRailDestination(
                                icon: d.icon,
                                selectedIcon: d.selectedIcon,
                                label: Text(d.label)))
                            .toList())),
                const VerticalDivider(width: 1),
                Expanded(child: content)
              ])));
            return Scaffold(
                body: SafeArea(child: content),
                bottomNavigationBar: NavigationBar(
                    selectedIndex: tab,
                    onDestinationSelected: (v) => setState(() => tab = v),
                    destinations: destinations));
          }));
  Widget home() =>
      ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 32), children: [
        const Row(children: [
          Text('TABLE',
              style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                  color: coral)),
          Spacer(),
          Text('맛있는 발견',
              style:
                  TextStyle(color: Colors.black54, fontWeight: FontWeight.w600))
        ]),
        const SizedBox(height: 22),
        const Text('오늘은 어디에서\n맛있는 시간을 보낼까요?',
            style: TextStyle(
                fontSize: 27, height: 1.25, fontWeight: FontWeight.bold)),
        const SizedBox(height: 18),
        InkWell(
            onTap: () => setState(() => tab = 1),
            borderRadius: BorderRadius.circular(14),
            child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: const Color(0xfff5f5f5),
                    borderRadius: BorderRadius.circular(14)),
                child: const Row(children: [
                  Icon(Icons.search, color: coral),
                  SizedBox(width: 10),
                  Expanded(
                      child: Text('지역, 식당, 메뉴를 검색해 보세요',
                          style: TextStyle(color: Colors.black54))),
                  Icon(Icons.tune, color: Colors.black38, size: 19)
                ]))),
        const SizedBox(height: 16),
        InkWell(
            onTap: () => setState(() => tab = 1),
            borderRadius: BorderRadius.circular(20),
            child: Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
                decoration: BoxDecoration(
                    color: const Color(0xfffff0eb),
                    borderRadius: BorderRadius.circular(20)),
                child: Row(children: [
                  const Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('TABLE · WAITLIST',
                            style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                                color: coral)),
                        SizedBox(height: 8),
                        Text('기다리는 시간도\n내 하루답게.',
                            style: TextStyle(
                                fontSize: 20,
                                height: 1.2,
                                fontWeight: FontWeight.bold)),
                        SizedBox(height: 6),
                        Text('내 순서를 확인하고 편하게 대기해요',
                            style:
                                TextStyle(fontSize: 12, color: Colors.black54)),
                      ])),
                  const SizedBox(width: 8),
                  ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset('assets/waitlist_hero.png',
                          width: 116, height: 78, fit: BoxFit.cover)),
                ]))),
        const SizedBox(height: 24),
        const Row(children: [
          Expanded(
              child: Text('지금 주목할 식당',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold))),
          Text('좋은 시간에 어울리는 공간',
              style: TextStyle(color: Colors.black54, fontSize: 12))
        ]),
        const SizedBox(height: 14),
        ...restaurants.map((r) => restaurantCard(context, r))
      ]);
  Widget search() {
    final filtered = restaurants
        .where((r) =>
            (category == '전체' || r.category == category) &&
            ('${r.name} ${r.area} ${r.category} ${r.description}'
                .contains(query.trim())))
        .toList();
    return Column(children: [
      Padding(
          padding: const EdgeInsets.all(20),
          child: TextField(
              onChanged: (v) => setState(() => query = v),
              decoration: InputDecoration(
                  hintText: '식당, 지역, 메뉴 검색',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: const Color(0xfff5f5f5),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none)))),
      SizedBox(
          height: 48,
          child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: ['전체', '한식', '일식', '이탈리안', '양식', '고기', '아시안']
                  .map((c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                          label: Text(c),
                          selected: category == c,
                          onSelected: (_) => setState(() => category = c))))
                  .toList())),
      Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('검색 결과가 없습니다'),
                  const SizedBox(height: 8),
                  TextButton(
                      onPressed: () => setState(() => category = '전체'),
                      child: const Text('카테고리 초기화'))
                ]))
              : ListView(padding: const EdgeInsets.all(20), children: [
                  Text('${filtered.length}개의 식당',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),
                  ...filtered.map((r) => restaurantCard(context, r))
                ]))
    ]);
  }

  Widget saved() {
    final items =
        restaurants.where((r) => store.favorites.contains(r.id)).toList();
    return page(
        '찜한 식당',
        items.isEmpty
            ? const Center(child: Text('마음에 드는 식당을 찜해 보세요'))
            : ListView(
                padding: const EdgeInsets.all(20),
                children:
                    items.map((r) => restaurantCard(context, r)).toList()));
  }

  Widget bookings() => page('내 예약', const MyReservationsPage());
  Widget profile() => page(
      '마이',
      ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        const AccountSummary(),
        const SizedBox(height: 22),
        const Text('이용 공간 선택',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        const Text('각 역할에 맞는 메뉴와 안내를 제공합니다.',
            style: TextStyle(color: Colors.black54)),
        const SizedBox(height: 10),
        Card(
            color: Colors.white,
            child: ListTile(
                leading: const CircleAvatar(
                    backgroundColor: Color(0xffffeee8),
                    child: Icon(Icons.person_outline, color: coral)),
                title: const Text('일반 사용자',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('식당을 찾고 예약·웨이팅을 이용합니다.'),
                trailing: const Icon(Icons.check_circle, color: coral),
                onTap: () => setState(() => tab = 0))),
        Card(
            color: Colors.white,
            child: ListTile(
                leading: const CircleAvatar(
                    backgroundColor: Color(0xffeef2ff),
                    child: Icon(Icons.storefront_outlined,
                        color: Color(0xff5166a8))),
                title: const Text('식당 운영자',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('현장 웨이팅과 예약 요청을 관리합니다.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const WaitingManagerPage())))),
        Card(
            color: Colors.white,
            child: ListTile(
                leading: const CircleAvatar(
                    backgroundColor: Color(0xfff3efff),
                    child: Icon(Icons.space_dashboard_outlined,
                        color: Color(0xff7259a8))),
                title: const Text('플랫폼 관리자',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('샘플 매장 운영 상태를 모니터링합니다.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AdminDashboardPage())))),
        const SizedBox(height: 18),
        const Divider(),
        ListTile(
            leading: const Icon(Icons.favorite_border),
            title: const Text('찜한 식당'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => tab = 2)),
        ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: const Text('예약 내역'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => setState(() => tab = 3)),
        ListTile(
            leading: const Icon(Icons.confirmation_number_outlined),
            title: const Text('내 웨이팅'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const WaitingTicketsPage()))),
        const Divider(),
        const ListTile(
            title: Text('데모 안내'),
            subtitle:
                Text('식당 정보는 예시이며 예약은 이 기기에 저장됩니다. 실제 예약이나 결제는 발생하지 않습니다.'))
      ]));
  Widget page(String title, Widget body) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Text(title,
                style: const TextStyle(
                    fontSize: 24, fontWeight: FontWeight.bold))),
        Expanded(child: body)
      ]);
}

Widget picture(String url, {double aspectRatio = 16 / 9}) => AspectRatio(
    aspectRatio: aspectRatio,
    child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Image.network(url,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
                color: const Color(0xffece8e3),
                child: const Icon(Icons.restaurant,
                    size: 42, color: Colors.white)))));
Widget restaurantCard(BuildContext context, Restaurant r) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Center(
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: InkWell(
                onTap: () => Navigator.push(
                    context, MaterialPageRoute(builder: (_) => Detail(r: r))),
                borderRadius: BorderRadius.circular(16),
                child: Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    color: Colors.white,
                    child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Row(children: [
                          SizedBox(
                              width: 124,
                              child: picture(r.image, aspectRatio: 4 / 3)),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                Row(children: [
                                  Expanded(
                                      child: Text(r.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.bold))),
                                  IconButton(
                                      visualDensity: VisualDensity.compact,
                                      constraints:
                                          const BoxConstraints.tightFor(
                                              width: 36, height: 36),
                                      padding: EdgeInsets.zero,
                                      onPressed: () => store.toggle(r.id),
                                      icon: Icon(
                                          store.favorites.contains(r.id)
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          size: 20,
                                          color: store.favorites.contains(r.id)
                                              ? coral
                                              : Colors.black54))
                                ]),
                                const SizedBox(height: 2),
                                Text(
                                    '★ ${r.rating}  ·  ${r.area}  ·  ${r.category}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.black54, fontSize: 12)),
                                const SizedBox(height: 6),
                                Text(r.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.black87, fontSize: 13)),
                                const SizedBox(height: 4),
                                Text(r.price,
                                    style: const TextStyle(
                                        color: coral,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12))
                              ]))
                        ])))))));

class Detail extends StatelessWidget {
  final Restaurant r;
  const Detail({super.key, required this.r});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: store,
      builder: (context, _) => Scaffold(
          appBar: AppBar(title: Text(r.name), actions: [
            IconButton(
                onPressed: () => store.toggle(r.id),
                icon: Icon(
                    store.favorites.contains(r.id)
                        ? Icons.favorite
                        : Icons.favorite_border,
                    color: coral))
          ]),
          body: LayoutBuilder(builder: (context, constraints) {
            final width = MediaQuery.sizeOf(context).width;
            final heroRatio = width < 600
                ? 16 / 9
                : width < 1100
                    ? 2.6
                    : 3.3;
            return ListView(padding: const EdgeInsets.all(20), children: [
              Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: picture(r.image, aspectRatio: heroRatio))),
              const SizedBox(height: 18),
              Text(r.name,
                  style: const TextStyle(
                      fontSize: 27, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                  '★ ${r.rating}  ·  ${r.area}  ·  ${r.category}  ·  ${r.price}'),
              const Divider(height: 36),
              const Text('식당 소개',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(r.description),
              const SizedBox(height: 24),
              StoreVisitInfo(restaurant: r),
              const Divider(height: 36),
              const Text('메뉴',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('시그니처 메뉴'),
                  trailing: Text('샘플 가격'))
            ]);
          }),
          bottomNavigationBar: SafeArea(
              child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Expanded(
                        child: WaitingDetailButton(
                            storeId: r.id, storeName: r.name)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: coral,
                                padding: const EdgeInsets.all(16)),
                            onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => BookingPage(r: r))),
                            child: const Text('예약하기')))
                  ])))));
}

class StoreVisitInfo extends StatefulWidget {
  final Restaurant restaurant;
  const StoreVisitInfo({super.key, required this.restaurant});

  @override
  State<StoreVisitInfo> createState() => _StoreVisitInfoState();
}

class _StoreVisitInfoState extends State<StoreVisitInfo> {
  late Future<Map<String, dynamic>> info;

  @override
  void initState() {
    super.initState();
    info = waitingApi.summary(widget.restaurant.id);
  }

  @override
  void didUpdateWidget(covariant StoreVisitInfo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.restaurant.id != widget.restaurant.id) {
      info = waitingApi.summary(widget.restaurant.id);
    }
  }

  Future<void> _openMap(String address) async {
    await _openKakaoMap(address);
  }

  Widget _line(IconData icon, String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 19, color: const Color(0xff70635f)),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(height: 1.45))),
      ]),
    );
  }

  String _updatedLabel(dynamic raw) {
    if (raw is! String) return '';
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return '';
    return '안내 갱신 ${date.month}월 ${date.day}일';
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
        future: info,
        builder: (context, snapshot) {
          final data = snapshot.data;
          return Card(
            margin: const EdgeInsets.only(top: 14),
            color: const Color(0xfffaf8f7),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('방문 안내',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('${widget.restaurant.area} 일대 · 예약 가능 시간',
                      style: const TextStyle(color: Colors.black54)),
                  if (snapshot.connectionState == ConnectionState.waiting)
                    const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: LinearProgressIndicator(minHeight: 2)),
                  if (snapshot.hasError)
                    const Padding(
                        padding: EdgeInsets.only(top: 10),
                        child: Text('방문 안내를 불러오지 못했습니다.')),
                  if (data != null) ...[
                    _line(Icons.schedule_outlined,
                        '${data['visit_open_time']}–${data['visit_close_time']} · ${(data['visit_slot_minutes'] as num?)?.toInt() ?? 30}분 간격'),
                    _line(
                        Icons.place_outlined, data['visit_address'] as String?),
                    _line(Icons.directions_subway_outlined,
                        data['transit_guide'] as String?),
                    _line(Icons.local_parking_outlined,
                        data['parking_guide'] as String?),
                    _line(Icons.event_seat_outlined,
                        data['seating_guide'] as String?),
                    _line(Icons.info_outline,
                        data['reservation_policy'] as String?),
                    if ((data['visit_address'] as String? ?? '')
                        .trim()
                        .isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () => _openMap(
                                (data['visit_address'] as String).trim()),
                            icon: const Icon(Icons.map_outlined),
                            label: const Text('카카오맵에서 위치 찾기'),
                          ),
                        ),
                      ),
                    if (_updatedLabel(data['info_updated_at']).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(_updatedLabel(data['info_updated_at']),
                            style: const TextStyle(
                                fontSize: 11, color: Colors.black54)),
                      ),
                    if ((data['visit_address'] as String? ?? '').isEmpty &&
                        (data['transit_guide'] as String? ?? '').isEmpty &&
                        (data['parking_guide'] as String? ?? '').isEmpty &&
                        (data['seating_guide'] as String? ?? '').isEmpty)
                      const Padding(
                          padding: EdgeInsets.only(top: 10),
                          child: Text('매장이 상세 방문 안내를 아직 등록하지 않았어요.')),
                  ],
                  const SizedBox(height: 8),
                  const Text('표시 정보는 데모용이며 실제 방문 전 매장에 확인해 주세요.',
                      style: TextStyle(fontSize: 11, color: Colors.black54)),
                ],
              ),
            ),
          );
        },
      );
}

class MyReservationsPage extends StatefulWidget {
  const MyReservationsPage({super.key});
  @override
  State<MyReservationsPage> createState() => _MyReservationsPageState();
}

class _MyReservationsPageState extends State<MyReservationsPage> {
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> watches = [];
  List<Map<String, dynamic>> alerts = [];
  bool loading = true;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = waitingReady ? waitingApi.client.auth.currentUser : null;
    if (user == null || user.isAnonymous) {
      if (mounted)
        setState(() {
          items = [];
          watches = [];
          alerts = [];
          loading = false;
        });
      return;
    }
    try {
      final result = await waitingApi.reservations();
      final watchRows = await waitingApi.reservationWatches();
      final alertRows = await waitingApi.reservationAlerts();
      if (mounted)
        setState(() {
          items = result;
          watches = watchRows;
          alerts = alertRows;
          error = null;
          loading = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = waitingError(e);
          loading = false;
        });
    }
  }

  Future<void> _cancel(Map<String, dynamic> request) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('예약 요청을 취소할까요?'),
              content: const Text('매장에 취소 상태가 바로 반영됩니다.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('돌아가기')),
                FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('취소하기'))
              ],
            ));
    if (ok != true) return;
    try {
      await waitingApi.cancelReservation(request['id'] as String);
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    }
  }

  Future<void> _cancelWatch(Map<String, dynamic> watch) async {
    try {
      await waitingApi.cancelReservationWatch(watch['id'] as String);
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    }
  }

  Future<void> _openAlert(Map<String, dynamic> alert) async {
    try {
      if (alert['read'] != true) {
        await waitingApi.markReservationAlertRead(alert['id'] as String);
      }
      final restaurant = restaurants
          .firstWhere((item) => item.id == (alert['store_id'] as num).toInt());
      final date = DateTime.tryParse(alert['visit_date'] as String? ?? '');
      if (!mounted) return;
      await Navigator.push<void>(
          context,
          MaterialPageRoute(
              builder: (_) => BookingPage(
                  r: restaurant, initialDate: date ?? DateTime.now())));
      await _load();
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = waitingReady ? waitingApi.client.auth.currentUser : null;
    if (loading) return const Center(child: CircularProgressIndicator());
    if (user == null || user.isAnonymous) {
      return Center(
          child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.lock_outline, size: 42),
          const SizedBox(height: 12),
          const Text('로그인하면 예약 내역을 확인할 수 있어요.'),
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () async {
                await Navigator.push<void>(context,
                    MaterialPageRoute(builder: (_) => const AccountPage()));
                _load();
              },
              child: const Text('로그인 / 회원가입'))
        ]),
      ));
    }
    if (error != null)
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(error!),
        TextButton(onPressed: _load, child: const Text('다시 시도'))
      ]));
    if (items.isEmpty && watches.isEmpty && alerts.isEmpty) {
      return const Center(child: Text('예약 요청이나 알림 내역이 없습니다.'));
    }
    return RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          const Text('예약 요청',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          if (items.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('아직 예약 요청이 없습니다.')),
          ...items.map((item) {
            final status = switch (item['status']) {
              'pending' => '매장 확인 중',
              'accepted' => '예약 확정',
              'declined' => '매장 미수락',
              'cancelled' => '취소됨',
              _ => '상태 확인 중'
            };
            return Card(
                color: Colors.white,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  title: Text(item['store_name'] as String? ?? '식당',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                      '${item['visit_date']} ${item['visit_time']} · ${item['people']}명\n$status'),
                  isThreeLine: true,
                  trailing: ['pending', 'accepted'].contains(item['status'])
                      ? TextButton(
                          onPressed: () => _cancel(item),
                          child: const Text('취소'))
                      : null,
                ));
          }),
          const Divider(height: 32),
          const Text('빈자리 알림 신청',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          const Text('매장이 좌석을 열고 알림을 보내면 이 화면에 표시됩니다.'),
          if (watches.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('신청 중인 알림이 없습니다.')),
          ...watches.map((watch) => Card(
                child: ListTile(
                  title:
                      Text('${watch['store_name']} · ${watch['visit_date']}'),
                  subtitle: Text('${watch['people']}명 · 날짜 중 빈자리 알림'),
                  trailing: TextButton(
                      onPressed: () => _cancelWatch(watch),
                      child: const Text('취소')),
                ),
              )),
          const Divider(height: 32),
          const Text('받은 빈자리 알림',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          if (alerts.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('아직 받은 알림이 없습니다.')),
          ...alerts.map((alert) => Card(
                color: alert['read'] == true
                    ? Colors.white
                    : const Color(0xfffff4ef),
                child: ListTile(
                  title: Text(
                      '${alert['store_name']} · ${alert['visit_date']} ${alert['visit_time']}'),
                  subtitle: Text('${alert['seats']}석이 열렸어요. 알림은 예약 확정이 아닙니다.'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openAlert(alert),
                ),
              )),
        ]));
  }
}

class BookingPage extends StatefulWidget {
  final Restaurant r;
  final DateTime? initialDate;
  final Future<Map<String, dynamic>> Function()? loadSchedule;
  const BookingPage(
      {super.key, required this.r, this.initialDate, this.loadSchedule});
  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  DateTime date =
      DateUtils.dateOnly(DateTime.now().add(const Duration(days: 1)));
  int people = 2;
  String? time;
  Map<String, dynamic>? schedule;
  bool loading = true, busy = false;
  String? error;
  final customerName = TextEditingController();
  final customerPhone = TextEditingController();

  String get dateText =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  List<String> get slots => schedule == null
      ? []
      : buildVisitSlots(
          openTime: schedule!['visit_open_time'] as String,
          closeTime: schedule!['visit_close_time'] as String,
          intervalMinutes: (schedule!['visit_slot_minutes'] as num).toInt(),
          visitDate: date);

  @override
  void initState() {
    super.initState();
    if (widget.initialDate != null) {
      date = DateUtils.dateOnly(widget.initialDate!);
    }
    _load();
  }

  @override
  void dispose() {
    customerName.dispose();
    customerPhone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final s = await (widget.loadSchedule?.call() ??
          waitingApi.summary(widget.r.id));
      if (mounted)
        setState(() {
          schedule = s;
          loading = false;
          error = null;
          if (!slots.contains(time)) time = null;
        });
      final user = waitingReady ? waitingApi.client.auth.currentUser : null;
      if (user != null && !user.isAnonymous) {
        final p = await waitingApi.client
            .from('profiles')
            .select('display_name,phone')
            .eq('id', user.id)
            .maybeSingle();
        if (mounted && p != null)
          setState(() {
            customerName.text = p['display_name'] as String? ?? '';
            customerPhone.text = p['phone'] as String? ?? '';
          });
      }
    } catch (e) {
      if (mounted)
        setState(() {
          loading = false;
          error = waitingError(e);
        });
    }
  }

  Future<void> _chooseDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: today,
        lastDate: today.add(const Duration(days: 90)),
        helpText: '방문 날짜 선택',
        confirmText: '선택');
    if (selected != null && mounted)
      setState(() {
        date = DateUtils.dateOnly(selected);
        if (!slots.contains(time)) time = null;
      });
  }

  Future<void> _submit() async {
    if (busy || time == null || schedule == null) return;
    final user = waitingApi.client.auth.currentUser;
    if (user == null || user.isAnonymous) {
      await Navigator.push<void>(
          context, MaterialPageRoute(builder: (_) => const AccountPage()));
      if (mounted) setState(() {});
      return;
    }
    if (customerName.text.trim().isEmpty || customerPhone.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('예약 확인을 위해 이름과 연락처를 입력해 주세요.')));
      return;
    }
    setState(() => busy = true);
    try {
      await waitingApi.client.from('profiles').upsert({
        'id': user.id,
        'display_name': customerName.text.trim(),
        'phone': customerPhone.text.trim()
      });
      await waitingApi.reservationRequest(
          widget.r.id, people, newRequestId(), dateText, time!);
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
                title: const Text('예약 요청을 보냈어요'),
                content: Text(
                    '${widget.r.name}\n$dateText $time · $people명\n\n매장 확인 후 확정됩니다. 마이 > 예약에서 상태를 확인할 수 있어요.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('확인'))
                ],
              ));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _watchDate() async {
    var user = waitingReady ? waitingApi.client.auth.currentUser : null;
    if (user == null || user.isAnonymous) {
      await Navigator.push<void>(
          context, MaterialPageRoute(builder: (_) => const AccountPage()));
      user = waitingReady ? waitingApi.client.auth.currentUser : null;
      if (user == null || user.isAnonymous || !mounted) return;
    }
    final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('빈자리 알림을 신청할까요?'),
              content: Text(
                  '${widget.r.name} · $dateText · $people명\n\n매장이 이 날짜의 좌석을 열고 알림을 보낼 때 앱 안에서 확인할 수 있어요. 알림은 좌석을 예약하거나 확정하지 않습니다.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('닫기')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('알림 신청')),
              ],
            ));
    if (confirm != true || !mounted) return;
    try {
      await waitingApi.watchReservationDate(widget.r.id, dateText, people);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('알림 신청을 저장했어요. 마이 > 예약에서 관리할 수 있습니다.')));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(waitingError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = waitingReady ? waitingApi.client.auth.currentUser : null;
    final signedIn = user != null && !user.isAnonymous;
    return Scaffold(
      appBar: AppBar(title: const Text('예약하기')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              Text(widget.r.name,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(error ??
                  '예약 가능 시간 ${schedule?['visit_open_time']}–${schedule?['visit_close_time']} · ${(schedule?['visit_slot_minutes'] as num?)?.toInt() ?? 30}분 간격'),
              if ((schedule?['reservation_policy'] as String? ?? '')
                  .trim()
                  .isNotEmpty)
                Card(
                  color: const Color(0xfffff8ef),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.info_outline, color: coral),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(
                                  schedule!['reservation_policy'] as String)),
                        ]),
                  ),
                ),
              if ((schedule?['visit_address'] as String? ?? '')
                  .trim()
                  .isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.place_outlined),
                  title: Text(schedule!['visit_address'] as String),
                  subtitle: Text([
                    schedule!['transit_guide'],
                    schedule!['parking_guide'],
                  ]
                      .whereType<String>()
                      .where((text) => text.trim().isNotEmpty)
                      .join('\n')),
                  trailing: IconButton(
                    tooltip: '카카오맵에서 위치 찾기',
                    onPressed: () =>
                        _openKakaoMap(schedule!['visit_address'] as String),
                    icon: const Icon(Icons.map_outlined),
                  ),
                ),
              const SizedBox(height: 22),
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(dateText),
                  subtitle: const Text('날짜'),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: _chooseDate),
              const Divider(),
              const Text('인원',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Row(children: [
                IconButton(
                    onPressed:
                        people > 1 ? () => setState(() => people--) : null,
                    icon: const Icon(Icons.remove_circle_outline)),
                Text('$people명'),
                IconButton(
                    onPressed:
                        people < 8 ? () => setState(() => people++) : null,
                    icon: const Icon(Icons.add_circle_outline))
              ]),
              const Divider(),
              const Text('시간',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              if (slots.isEmpty)
                const Text('선택한 날짜에 남은 예약 시간이 없습니다. 다른 날짜를 선택해 주세요.'),
              Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: slots
                      .map((t) => ChoiceChip(
                          label: Text(t),
                          selected: time == t,
                          onSelected: (_) => setState(() => time = t)))
                      .toList()),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _watchDate,
                icon: const Icon(Icons.notifications_none),
                label: const Text('이 날짜 빈자리 알림 신청'),
              ),
              const Text('알림은 앱 안에 도착하며 예약이 자동 확정되지 않습니다.',
                  style: TextStyle(fontSize: 12, color: Colors.black54)),
              if (time != null)
                VisitWeatherCard(
                  key: ValueKey('${widget.r.id}-$dateText-$time'),
                  area: widget.r.area,
                  latitude: widget.r.latitude,
                  longitude: widget.r.longitude,
                  date: date,
                  time: time!,
                ),
              const SizedBox(height: 24),
              if (signedIn) ...[
                const Text('예약자 정보',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                TextField(
                    controller: customerName,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: '이름')),
                const SizedBox(height: 10),
                TextField(
                    controller: customerPhone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: '휴대폰 번호')),
              ] else
                OutlinedButton.icon(
                    onPressed: () => Navigator.push<void>(context,
                        MaterialPageRoute(builder: (_) => const AccountPage())),
                    icon: const Icon(Icons.login),
                    label: const Text('예약 요청 전 로그인')),
              const SizedBox(height: 18),
              const Text(
                  '예약은 매장의 수락 후 확정됩니다. 현장 웨이팅은 도착 순서대로 별도 접수하며, 예약과는 다른 기능입니다.',
                  style: TextStyle(color: Colors.black54)),
            ]),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: coral,
                      padding: const EdgeInsets.all(16)),
                  onPressed: time == null || busy ? null : _submit,
                  child: Text(busy ? '요청 중…' : '예약 요청 보내기')))),
    );
  }
}
