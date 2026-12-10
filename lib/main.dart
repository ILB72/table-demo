import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'waiting.dart';
import 'role_tutorial.dart';
import 'admin_dashboard.dart';
import 'catalog.dart';
export 'catalog.dart' show restaurants, Restaurant, coral;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initWaiting();
  } catch (_) {
    waitingReady = false;
  }
  runApp(const TableApp());
}

class Booking {
  final int id, restaurantId, people;
  final String date, time;
  bool cancelled;
  Booking(this.id, this.restaurantId, this.people, this.date, this.time,
      {this.cancelled = false});
  Map<String, dynamic> toJson() => {
        'id': id,
        'restaurantId': restaurantId,
        'people': people,
        'date': date,
        'time': time,
        'cancelled': cancelled
      };
  factory Booking.fromJson(Map<String, dynamic> j) => Booking(
      j['id'] as int,
      j['restaurantId'] as int,
      j['people'] as int,
      j['date'] as String,
      j['time'] as String,
      cancelled: j['cancelled'] as bool? ?? false);
}

class Store extends ChangeNotifier {
  Set<int> favorites = {};
  List<Booking> bookings = [];
  SharedPreferences? prefs;
  Future<void> load() async {
    prefs = await SharedPreferences.getInstance();
    favorites =
        (prefs!.getStringList('favorites') ?? []).map(int.parse).toSet();
    try {
      bookings = (jsonDecode(prefs!.getString('bookings') ?? '[]') as List)
          .map((e) => Booking.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      bookings = [];
    }
    notifyListeners();
  }

  Future<void> save() async {
    await prefs?.setStringList(
        'favorites', favorites.map((e) => '$e').toList());
    await prefs?.setString(
        'bookings', jsonEncode(bookings.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  void toggle(int id) {
    favorites.contains(id) ? favorites.remove(id) : favorites.add(id);
    save();
  }

  void book(Restaurant r, int people, String date, String time) {
    bookings.insert(
        0,
        Booking(
            DateTime.now().microsecondsSinceEpoch, r.id, people, date, time));
    save();
  }

  void cancel(Booking b) {
    b.cancelled = true;
    save();
  }
}

final store = Store();
void reviewBooking(
    BuildContext context, Restaurant r, int people, String date, String time) {
  showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
              title: const Text('예약 내용을 확인해 주세요'),
              content: Text(
                  '${r.name}\n$date $time · $people명\n\n취소 수수료: 없음 (데모)\n이 예약은 실제 식당에 전달되지 않습니다.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('수정')),
                FilledButton(
                    onPressed: () {
                      store.book(r, people, date, time);
                      Navigator.pop(dialogContext);
                      showDialog<void>(
                          context: context,
                          barrierDismissible: false,
                          builder: (doneContext) => AlertDialog(
                                  title: const Text('예약이 완료됐어요'),
                                  content: Text(
                                      '${r.name}\n$date $time · $people명\n\n데모 예약으로 실제 식당에 전달되지 않습니다.'),
                                  actions: [
                                    TextButton(
                                        onPressed: () {
                                          Navigator.pop(doneContext);
                                          Navigator.pop(context);
                                          Navigator.pop(context);
                                        },
                                        child: const Text('확인'))
                                  ]));
                    },
                    child: const Text('예약 확정'))
              ]));
}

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

  Widget bookings() => page(
      '내 예약',
      store.bookings.isEmpty
          ? const Center(child: Text('아직 예약 내역이 없습니다'))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: store.bookings.map((b) {
                final r = restaurants.firstWhere((r) => r.id == b.restaurantId);
                return Card(
                    color: Colors.white,
                    child: ListTile(
                        contentPadding: const EdgeInsets.all(16),
                        title: Text(r.name,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                            '${b.date}  ${b.time} · ${b.people}명\n${b.cancelled ? '취소됨' : '예약 완료 (데모)'}'),
                        isThreeLine: true,
                        trailing: b.cancelled
                            ? null
                            : TextButton(
                                onPressed: () => confirmCancel(context, b),
                                child: const Text('취소'))));
              }).toList()));
  Widget profile() => page(
      '마이',
      ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
        Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: const Color(0xfff7f5f4),
                borderRadius: BorderRadius.circular(18)),
            child: const Row(children: [
              CircleAvatar(
                  backgroundColor: Color(0xffffe7e1),
                  child: Icon(Icons.person_outline, color: coral)),
              SizedBox(width: 14),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('게스트님, 반가워요',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    SizedBox(height: 3),
                    Text('예약과 웨이팅을 한곳에서 관리해요',
                        style: TextStyle(color: Colors.black54, fontSize: 12))
                  ]))
            ])),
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
                subtitle: const Text('매장 대기 접수, 방문 요청과 호출을 관리합니다.'),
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

void confirmCancel(BuildContext context, Booking b) => showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
            title: const Text('예약을 취소할까요?'),
            content: const Text('데모 예약이 취소됩니다.\n취소 수수료: 없음'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(c), child: const Text('돌아가기')),
              TextButton(
                  onPressed: () {
                    store.cancel(b);
                    Navigator.pop(c);
                  },
                  child: const Text('예약 취소'))
            ]));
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
              const Text('방문 안내',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text('${r.area} · 샘플 주소', style: const TextStyle(height: 1.8)),
              const Text('방문 신청 가능 시간',
                  style: TextStyle(height: 1.8, fontWeight: FontWeight.w600)),
              StoreVisitHours(storeId: r.id),
              const Text('표시된 정보는 데모용입니다.', style: TextStyle(height: 1.8)),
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

class BookingPage extends StatefulWidget {
  final Restaurant r;
  const BookingPage({super.key, required this.r});
  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  DateTime date = DateTime.now().add(const Duration(days: 1));
  int people = 2;
  String? time;
  String get dateText =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('예약하기')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text(widget.r.name,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
        const SizedBox(height: 26),
        const Text('날짜',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(dateText),
            trailing: const Icon(Icons.calendar_today),
            onTap: () async {
              final d = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 90)));
              if (d != null) setState(() => date = d);
            }),
        const Divider(),
        const SizedBox(height: 10),
        const Text('인원',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Row(children: [
          IconButton(
              onPressed: people > 1 ? () => setState(() => people--) : null,
              icon: const Icon(Icons.remove_circle_outline)),
          Text('$people명'),
          IconButton(
              onPressed: people < 8 ? () => setState(() => people++) : null,
              icon: const Icon(Icons.add_circle_outline))
        ]),
        const Divider(),
        const SizedBox(height: 10),
        const Text('시간',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Wrap(
            spacing: 8,
            children: ['11:30', '12:00', '13:00', '17:30', '18:00', '19:00']
                .map((t) => ChoiceChip(
                    label: Text(t),
                    selected: time == t,
                    onSelected: (_) => setState(() => time = t)))
                .toList()),
        const SizedBox(height: 24),
        const Text('취소 수수료: 없음 (데모)\n실제 식당에 전달되지 않으며 결제가 발생하지 않습니다.',
            style: TextStyle(color: Colors.black54))
      ]),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                  style: FilledButton.styleFrom(
                      backgroundColor: coral,
                      padding: const EdgeInsets.all(16)),
                  onPressed: time == null
                      ? null
                      : () => reviewBooking(
                          context, widget.r, people, dateText, time!),
                  child: const Text('예약 내용 확인')))));
}
