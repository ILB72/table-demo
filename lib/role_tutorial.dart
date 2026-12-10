import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'waiting_tutorial.dart';

enum FirstRunRole { customer, restaurant, platformAdmin }

/// Shows each role's safe, local-only walkthrough once per browser/device.
Future<void> showFirstRunTutorial(
    BuildContext context, FirstRunRole role) async {
  final prefs = await SharedPreferences.getInstance();
  final key = switch (role) {
    FirstRunRole.customer => 'walkthrough_customer_v2',
    FirstRunRole.restaurant => 'walkthrough_restaurant_v1',
    FirstRunRole.platformAdmin => 'walkthrough_platform_admin_v1',
  };
  final legacyCustomerDone = role == FirstRunRole.customer &&
      (prefs.getBool('waiting_tutorial_seen') ?? false);
  if ((prefs.getBool(key) ?? false) || legacyCustomerDone) {
    if (legacyCustomerDone) await prefs.setBool(key, true);
    return;
  }
  // Mark before navigation so interruption never causes an unwanted repeat.
  await prefs.setBool(key, true);
  if (!context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => switch (role) {
      FirstRunRole.customer => const WaitingTutorialPage(),
      FirstRunRole.restaurant => const RoleTutorialPage(restaurant: true),
      FirstRunRole.platformAdmin => const RoleTutorialPage(restaurant: false),
    },
  ));
}

/// An interactive, isolated training area; all values are fake and in-memory.
class RoleTutorialPage extends StatefulWidget {
  final bool restaurant;
  const RoleTutorialPage({super.key, required this.restaurant});

  @override
  State<RoleTutorialPage> createState() => _RoleTutorialPageState();
}

class _RoleTutorialPageState extends State<RoleTutorialPage> {
  int step = 0;
  bool remoteOpen = true;
  bool called = false;
  bool seated = false;
  bool accepted = false;
  String filter = '전체';
  int selectedStore = 0;

  static const accent = Color(0xffe85b4b);

  @override
  Widget build(BuildContext context) {
    final titles = widget.restaurant
        ? ['대기 팀을 한곳에서 확인해요', '원격 접수를 조절해요', '호출하고 입장을 처리해요', '예약 요청을 확인해요']
        : ['운영 현황을 살펴봐요', '매장을 조건별로 찾아요', '상태를 확인해요', '권한 경계를 확인해요'];
    final notes = widget.restaurant
        ? [
            '현장·원격 접수가 같은 대기판에 모여요.',
            '접수를 열거나 닫으면 고객 화면에 바로 반영돼요.',
            '호출과 입장은 서로 다른 상태로 기록돼요.',
            '예약 요청을 수락하면 방문 일정이 확정돼요.'
          ]
        : [
            '전체 대기 현황과 매장 상태를 빠르게 확인해요.',
            '상태 필터를 눌러 운영이 필요한 매장을 골라요.',
            '매장 운영 정보는 이 화면에서 확인만 할 수 있어요.',
            '실제 변경은 권한이 있는 식당 계정에서 처리해요.'
          ];
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.restaurant ? '식당 운영 연습' : '플랫폼 관리자 연습'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('건너뛰기')),
          ]),
      body: SafeArea(
          child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
            Row(children: [
              Text('연습 ${step + 1} / 4',
                  style: const TextStyle(
                      color: accent, fontWeight: FontWeight.bold)),
              const Spacer(),
              const Text('약 1분', style: TextStyle(color: Colors.black54))
            ]),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: (step + 1) / 4,
                color: accent,
                backgroundColor: const Color(0xffffe9e4)),
            const SizedBox(height: 22),
            Text(titles[step],
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(notes[step],
                style: const TextStyle(fontSize: 15, height: 1.45)),
            const SizedBox(height: 8),
            const Text('연습 데이터입니다. 실제 매장·대기열은 변경되지 않아요.',
                style: TextStyle(fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 20),
            if (widget.restaurant) _restaurantStep() else _adminStep(),
            const SizedBox(height: 20),
            Row(children: [
              if (step > 0)
                TextButton(
                    onPressed: () => setState(() => step--),
                    child: const Text('이전')),
              const Spacer(),
              FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  onPressed: step == 3
                      ? () => Navigator.pop(context)
                      : () => setState(() => step++),
                  child: Text(step == 3 ? '연습 마치기' : '다음')),
            ]),
          ])),
    );
  }

  Widget _restaurantStep() => switch (step) {
        0 => Column(children: [
            _ticket(18, '원격', '대기 중'),
            _ticket(19, '현장', '대기 중'),
            _ticket(20, '원격', '호출'),
            const SizedBox(height: 8),
            const Text('번호 · 인원 · 접수 방식 · 진행 상태를 함께 확인합니다.',
                style: TextStyle(color: Colors.black54)),
          ]),
        1 => Card(
              child: SwitchListTile(
            title: const Text('원격 웨이팅 접수',
                style: TextStyle(fontWeight: FontWeight.bold)),
            subtitle:
                Text(remoteOpen ? '접수 중 · 고객에게 표시됨' : '접수 마감 · 새 요청을 받지 않음'),
            value: remoteOpen,
            onChanged: (v) => setState(() => remoteOpen = v),
          )),
        2 => Card(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('18번 · 2명 · 원격',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(seated
                          ? '입장 완료'
                          : called
                              ? '호출 완료 · 고객 확인 대기'
                              : '대기 중'),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, children: [
                        if (!called)
                          FilledButton(
                              onPressed: () => setState(() => called = true),
                              child: const Text('호출')),
                        if (called && !seated)
                          FilledButton(
                              onPressed: () => setState(() => seated = true),
                              child: const Text('입장 확인')),
                      ]),
                    ]))),
        _ => Card(
              child: ListTile(
            leading: const Icon(Icons.event_available, color: accent),
            title: const Text('12월 12일 18:00 · 2명 예약 요청'),
            subtitle:
                Text(accepted ? '연습상 수락됨 · 실제 확정 아님' : '수락 전에는 방문이 확정되지 않음'),
            trailing: TextButton(
                onPressed: () => setState(() => accepted = !accepted),
                child: Text(accepted ? '되돌리기' : '수락 연습')),
          )),
      };

  Widget _ticket(int number, String channel, String status) => Card(
          child: ListTile(
        leading: CircleAvatar(
            backgroundColor: const Color(0xffffeee8), child: Text('$number')),
        title: Text('$number번 · ${number == 19 ? 3 : 2}명'),
        subtitle: Text('$channel 접수 · $status'),
        trailing: const Icon(Icons.drag_handle),
      ));

  Widget _adminStep() => switch (step) {
        0 => const Column(children: [
            Card(
                child: ListTile(
                    leading: Icon(Icons.groups_2_outlined),
                    title: Text('진행 중인 대기'),
                    trailing: Text('12팀'))),
            Card(
                child: ListTile(
                    leading: Icon(Icons.storefront_outlined),
                    title: Text('접수 중인 매장'),
                    trailing: Text('4곳'))),
            Card(
                child: ListTile(
                    leading: Icon(Icons.support_agent_outlined),
                    title: Text('확인 필요한 문의'),
                    trailing: Text('2건'))),
          ]),
        1 => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(
                spacing: 8,
                children: ['전체', '접수 중', '마감']
                    .map((v) => ChoiceChip(
                        label: Text(v),
                        selected: filter == v,
                        onSelected: (_) => setState(() => filter = v)))
                    .toList()),
            const SizedBox(height: 12),
            _adminStore(0, '온담', true),
            _adminStore(1, '비아 세라', false),
          ]),
        2 => Card(
            color: const Color(0xfffff4ef),
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: accent),
              title: Text(selectedStore == 0 ? '온담 · 접수 중' : '비아 세라 · 일시 마감'),
              subtitle: const Text('상태 확인은 가능하지만 이 연습 화면에서 매장 설정을 바꾸지는 않아요.'),
            )),
        _ => const Card(
            child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('플랫폼 운영자',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('서비스 지표와 문의를 확인합니다.'),
                      Divider(height: 24),
                      Text('식당 운영자',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Text('자신에게 연결된 매장의 대기 접수와 호출을 처리합니다.'),
                    ]))),
      };

  Widget _adminStore(int id, String name, bool open) {
    final visible = filter == '전체' ||
        (filter == '접수 중' && open) ||
        (filter == '마감' && !open);
    if (!visible) return const SizedBox.shrink();
    return Card(
        child: ListTile(
      title: Text(name),
      subtitle: Text(open ? '원격 접수 중 · 대기 3팀' : '현재 접수 마감'),
      trailing: Icon(
          open ? Icons.check_circle_outline : Icons.pause_circle_outline,
          color: open ? Colors.green : Colors.grey),
      onTap: () => setState(() => selectedStore = id),
    ));
  }
}
