import 'package:flutter/material.dart';

/// A self-contained customer walkthrough. All restaurants and queues are examples.
class WaitingTutorialPage extends StatefulWidget {
  const WaitingTutorialPage({super.key});
  @override
  State<WaitingTutorialPage> createState() => _WaitingTutorialPageState();
}

class _WaitingTutorialPageState extends State<WaitingTutorialPage> {
  int step = 0;
  int people = 2;
  int ahead = 2;
  int postpones = 0;
  bool called = false;
  bool hasBehind = true;
  bool yielded = false;

  void reset() => setState(() {
        step = 0;
        people = 2;
        ahead = 2;
        postpones = 0;
        called = false;
        hasBehind = true;
        yielded = false;
      });
  void advanceTime() => setState(() {
        if (ahead > 0) {
          ahead--;
        } else {
          called = true;
          step = 3;
        }
      });
  Future<void> confirmCancel() async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('연습 대기를 취소할까요?'),
              content: const Text('연습을 처음부터 다시 시작합니다.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('계속 연습')),
                TextButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('취소하기'))
              ],
            ));
    if (confirmed == true && mounted) reset();
  }

  @override
  Widget build(BuildContext context) {
    const accent = Color(0xffe85b4b);
    final titles = [
      '가고 싶은 식당을 골라요',
      '방문 인원을 고르고 접수해요',
      '내 순서를 확인해요',
      '호출되면 매장으로 가요'
    ];
    final guidance = [
      '예시 식당을 눌러 대기 정보를 확인해 보세요.',
      '인원을 선택하고 아래 버튼으로 연습 대기를 접수해 보세요.',
      '앞 팀 수와 예상 시간을 살펴보고, 다음 팀에 한 칸 양보하거나 줄 맨 뒤로 미뤄 보세요.',
      '실제 이용 시에는 매장의 호출 안내에 따라 방문해 주세요.',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('웨이팅 이용 연습'), actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('건너뛰기'))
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
                backgroundColor: const Color(0xffffe9e4),
                minHeight: 5),
            const SizedBox(height: 22),
            Text(titles[step],
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(guidance[step],
                style: const TextStyle(
                    fontSize: 15, height: 1.45, color: Colors.black87)),
            const SizedBox(height: 8),
            const Text('연습 화면입니다. 실제 대기 접수나 알림은 발생하지 않아요.',
                style: TextStyle(color: Colors.black54, fontSize: 13)),
            const SizedBox(height: 24),
            if (step == 0) ...[
              const Text('예시 식당',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                      key: const Key('example_store'),
                      onTap: () => setState(() => step = 1),
                      child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Row(children: [
                            Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                    color: const Color(0xffffe9e4),
                                    borderRadius: BorderRadius.circular(12)),
                                child: const Icon(Icons.restaurant,
                                    color: accent)),
                            const SizedBox(width: 14),
                            const Expanded(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text('예시 식당',
                                      style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold)),
                                  SizedBox(height: 5),
                                  Text('원격 웨이팅 · 2팀 대기 중')
                                ])),
                            const Icon(Icons.chevron_right),
                          ])))),
              const SizedBox(height: 12),
              FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  onPressed: () => setState(() => step = 1),
                  child: const Text('예시 식당 선택')),
            ],
            if (step == 1) ...[
              Card(
                  child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('예시 식당',
                                style: TextStyle(
                                    fontSize: 19, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 5),
                            const Text('현재 2팀 대기 중'),
                            const Divider(height: 30),
                            const Text('방문 인원',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            Row(children: [
                              IconButton(
                                  tooltip: '인원 줄이기',
                                  onPressed: people > 1
                                      ? () => setState(() => people--)
                                      : null,
                                  icon:
                                      const Icon(Icons.remove_circle_outline)),
                              Text('$people명', key: const Key('party_size')),
                              IconButton(
                                  tooltip: '인원 늘리기',
                                  onPressed: people < 8
                                      ? () => setState(() => people++)
                                      : null,
                                  icon: const Icon(Icons.add_circle_outline))
                            ]),
                          ]))),
              const SizedBox(height: 12),
              FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: accent),
                  onPressed: () => setState(() => step = 2),
                  child: const Text('연습 대기 접수')),
              TextButton(
                  onPressed: () => setState(() => step = 0),
                  child: const Text('이전')),
            ],
            if (step >= 2) ...[
              Card(
                  color: const Color(0xfffff2ee),
                  child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('예시 식당 · 연습 대기표',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            const Text('3번',
                                style: TextStyle(
                                    fontSize: 32, fontWeight: FontWeight.bold)),
                            Text('$people명 · ${called ? '입장 호출' : '대기 중'}'),
                            const SizedBox(height: 8),
                            if (!called)
                              Text('내 앞 $ahead팀',
                                  key: const Key('tutorial_ahead'),
                                  style: const TextStyle(
                                      color: accent,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold)),
                            if (called)
                              const Text('입장 호출 · 매장 안내를 확인해 주세요',
                                  key: Key('tutorial_called'),
                                  style: TextStyle(
                                      color: accent,
                                      fontWeight: FontWeight.bold)),
                            if (!called && ahead > 0)
                              Text('예상 ${ahead * 8}분 안팎 · 연습용 참고치',
                                  style: const TextStyle(
                                      fontSize: 12, color: Colors.black54)),
                            if (!called)
                              Wrap(children: [
                                if (hasBehind && !yielded)
                                  TextButton(
                                    onPressed: () => setState(() {
                                      ahead++;
                                      yielded = true;
                                      hasBehind = false;
                                    }),
                                    child: const Text('다음 팀에 한 칸 양보'),
                                  ),
                                TextButton(
                                    onPressed: postpones < 3 && hasBehind
                                        ? () => setState(() {
                                              ahead++;
                                              postpones++;
                                              hasBehind = false;
                                            })
                                        : null,
                                    child: Text('맨 뒤로 미루기 ($postpones/3)')),
                                TextButton(
                                    onPressed: confirmCancel,
                                    child: const Text('연습 취소')),
                              ]),
                          ]))),
              const SizedBox(height: 14),
              if (!called) ...[
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    onPressed: advanceTime,
                    child: const Text('시간 흐름 체험')),
                const SizedBox(height: 6),
                const Text('누를 때마다 예시 대기 순서가 한 팀씩 줄어듭니다.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: Colors.black54)),
              ] else ...[
                const Text('이 데모는 실제 푸시·문자 알림을 보내지 않아요.',
                    style: TextStyle(color: Colors.black54)),
                const SizedBox(height: 14),
                FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: accent),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('연습 마치고 시작하기')),
              ],
            ],
          ])),
    );
  }
}
