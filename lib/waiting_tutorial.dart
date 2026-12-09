import 'package:flutter/material.dart';

// An isolated, in-memory walkthrough. It never reads or writes shared queues.
class WaitingTutorialPage extends StatefulWidget {
  const WaitingTutorialPage({super.key});
  @override
  State<WaitingTutorialPage> createState() => _WaitingTutorialPageState();
}

class _Party {
  _Party(this.number, this.people, this.isMine, this.channel);
  final int number, people;
  final bool isMine;
  final String channel;
  String status = 'waiting';
  int postpones = 0;
}

class _WaitingTutorialPageState extends State<WaitingTutorialPage> {
  late List<_Party> parties;
  int nextNumber = 3, people = 2;
  bool staff = false;
  _Party? mine;
  @override
  void initState() {
    super.initState();
    _reset();
  }

  void _reset() {
    parties = [_Party(1, 2, false, '현장'), _Party(2, 3, false, '원격')];
    nextNumber = 3;
    people = 2;
    mine = null;
    staff = false;
  }

  List<_Party> get waiting =>
      parties.where((p) => p.status == 'waiting').toList();
  _Party? get called {
    for (final p in parties) {
      if (p.status == 'called') return p;
    }
    return null;
  }

  int get ahead {
    final i = waiting.indexOf(mine!);
    return i < 0 ? 0 : i;
  }

  String get guide {
    if (mine == null) return '1. 방문 인원을 고르고 원격 웨이팅을 접수해 보세요.';
    if (mine!.status == 'cancelled') return '웨이팅이 취소됐어요. 처음부터 다시 체험할 수 있어요.';
    if (mine!.status == 'seated') return '입장 완료! 접수부터 호출, 입장까지 모두 체험했어요.';
    if (mine!.status == 'called') return '내 차례가 왔어요! 매장 화면에서 입장 완료를 눌러 보세요.';
    return '2. 매장 화면으로 이동해 앞 팀을 호출하고 입장 처리해 보세요.';
  }

  void register() => setState(() {
        mine = _Party(nextNumber++, people, true, '원격');
        parties.add(mine!);
        // A later walk-in makes postponing observable without fabricating a real queue.
        parties.add(_Party(nextNumber++, 2, false, '현장'));
      });
  void postpone() => setState(() {
        final p = mine!;
        parties.remove(p);
        parties.add(p);
        p.postpones++;
      });
  void callNext() => setState(() {
        waiting.first.status = 'called';
      });
  void seat() => setState(() {
        called!.status = 'seated';
      });

  @override
  Widget build(BuildContext context) {
    final my = mine;
    return Scaffold(
      appBar: AppBar(
          title: const Text('웨이팅 직접 체험'),
          leading: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('닫기')),
          leadingWidth: 70,
          actions: [
            TextButton(
                onPressed: () => setState(_reset), child: const Text('처음부터')),
          ]),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: const Color(0xffffeee8),
                borderRadius: BorderRadius.circular(14)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('직접 눌러보는 튜토리얼',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(guide, key: const Key('guide')),
              const SizedBox(height: 8),
              const Text(
                  '등장하는 손님과 매장은 예시입니다. 이 화면의 조작은 다른 사용자의 대기열에 영향을 주지 않습니다.',
                  style: TextStyle(color: Colors.black54)),
            ])),
        const SizedBox(height: 18),
        SegmentedButton<bool>(segments: const [
          ButtonSegment(
              value: false,
              label: Text('고객 화면'),
              icon: Icon(Icons.person_outline)),
          ButtonSegment(
              value: true,
              label: Text('매장 화면'),
              icon: Icon(Icons.storefront_outlined))
        ], selected: {
          staff
        }, onSelectionChanged: (v) => setState(() => staff = v.first)),
        const SizedBox(height: 20),
        if (!staff) ...[
          const Text('예시 식당 · 원격 웨이팅',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (my == null) ...[
            Text('현재 ${waiting.length}팀 대기 중'),
            const SizedBox(height: 12),
            Row(children: [
              const Text('방문 인원'),
              IconButton(
                  onPressed: people > 1 ? () => setState(() => people--) : null,
                  icon: const Icon(Icons.remove_circle_outline)),
              Text('$people명'),
              IconButton(
                  onPressed: people < 8 ? () => setState(() => people++) : null,
                  icon: const Icon(Icons.add_circle_outline))
            ]),
            FilledButton(onPressed: register, child: const Text('원격 웨이팅 접수')),
          ] else ...[
            Card(
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('내 대기번호 ${my.number}번',
                              style: const TextStyle(
                                  fontSize: 19, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 5),
                          Text(
                              '${my.people}명 · ${switch (my.status) {
                                'waiting' => '대기 중',
                                'called' => '입장 호출',
                                'seated' => '입장 완료',
                                _ => '취소됨'
                              }}',
                              key: const Key('my_status')),
                          if (my.status == 'waiting')
                            Text('내 앞 $ahead팀',
                                key: const Key('ahead'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xffe4513f))),
                          if (my.status == 'called')
                            const Text('매장에서 입장을 호출했어요.'),
                          if (my.status == 'waiting')
                            Wrap(children: [
                              TextButton(
                                  onPressed:
                                      my.postpones < 3 && waiting.last != my
                                          ? postpone
                                          : null,
                                  child: Text('순서 미루기 (${my.postpones}/3)')),
                              TextButton(
                                  onPressed: () =>
                                      setState(() => my.status = 'cancelled'),
                                  child: const Text('대기 취소')),
                            ]),
                          if (my.status == 'called')
                            TextButton(
                                onPressed: () =>
                                    setState(() => my.status = 'cancelled'),
                                child: const Text('대기 취소')),
                        ]))),
            if (my.status == 'waiting' || my.status == 'called')
              TextButton.icon(
                  onPressed: () => setState(() => staff = true),
                  icon: const Icon(Icons.storefront_outlined),
                  label: const Text('매장 화면으로 이동')),
          ]
        ] else ...[
          const Text('예시 식당 · 매장 관리',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('대기 ${waiting.length}팀 · 호출 ${called == null ? 0 : 1}팀'),
          const SizedBox(height: 12),
          if (called != null)
            Card(
                color: const Color(0xffffeee8),
                child: ListTile(
                    title: Text(
                        '${called!.number}번 · ${called!.people}명${called!.isMine ? ' (나)' : ''}'),
                    subtitle: const Text('입장 호출 중'),
                    trailing: FilledButton(
                        onPressed: seat, child: const Text('입장 완료')))),
          if (called == null)
            FilledButton(
                onPressed: waiting.isNotEmpty ? callNext : null,
                child: const Text('다음 순서 호출')),
          const SizedBox(height: 16),
          const Text('대기 순서', style: TextStyle(fontWeight: FontWeight.bold)),
          if (waiting.isEmpty)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('대기 중인 팀이 없습니다.')),
          ...waiting.asMap().entries.map((entry) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text('${entry.key + 1}')),
              title: Text(
                  '${entry.value.number}번 · ${entry.value.people}명${entry.value.isMine ? ' (나)' : ''}'),
              subtitle: Text('${entry.value.channel} 접수'))),
          if (my != null)
            TextButton.icon(
                onPressed: () => setState(() => staff = false),
                icon: const Icon(Icons.person_outline),
                label: const Text('내 대기표 확인')),
        ],
        const SizedBox(height: 20),
        if (my?.status == 'seated')
          FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('체험 마치기')),
      ]),
    );
  }
}
