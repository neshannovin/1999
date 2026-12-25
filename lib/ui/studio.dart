import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/store.dart';
import '../core/cloud.dart';
import '../core/voice.dart';
import '../core/match.dart';
import 'ava.dart';

const _ink = Color(0xff103e45);
const _green = Color(0xff006f66);
const _mint = Color(0xffa5f6d6);
const _peach = Color(0xffffd4ad);
const _lavender = Color(0xffd6d2ff);
const activities = [
  (
    Icons.graphic_eq_rounded,
    'آینهٔ صدا',
    'جملهٔ خودت را بشنو و از حافظه تکرار کن',
  ),
  (
    Icons.swap_calls_rounded,
    'رفت و برگشت',
    'ببین در دو ترجمه چه چیزی تغییر می‌کند',
  ),
  (
    Icons.layers_rounded,
    'جعبهٔ جمله‌ها',
    'کارت بساز و در موعد بعدی به انگلیسی جواب بده',
  ),
  (
    Icons.forum_rounded,
    'یک گوشی، دو نفر',
    'فارسی و انگلیسی را به نوبت صحبت کنید',
  ),
  (
    Icons.local_fire_department_rounded,
    'سه واژه، یک داستان',
    'هر سه واژه را در یک روایت کوتاه جا بده',
  ),
];

class Lagoon extends StatelessWidget {
  final Widget child;
  const Lagoon({super.key, required this.child});
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              Color(0xff9ee7d8),
              Color(0xffedf7ef),
              Color(0xffd7dcff),
              Color(0xffffe0c9),
            ],
          ),
        ),
        child: child,
      );
}

class Frost extends StatelessWidget {
  final Widget child;
  const Frost(this.child, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(152),
              border: Border.all(color: Colors.white.withAlpha(220)),
              borderRadius: BorderRadius.circular(26),
            ),
            child: child,
          ),
        ),
      );
}

class _Wave extends CustomPainter {
  final double phase;
  _Wave(this.phase);
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    for (int i = 0; i < 64; i++) {
      final u = i / 64, x = size.width * u;
      final y = size.height * (.5 + .13 * math.sin(8 * u + phase));
      final a = 2 +
          size.height *
              .31 *
              math.pow(math.sin(u * math.pi), 2) *
              math.sin(u * 13 + phase).abs() *
              (.3 + .7 * math.cos(i * 2.6).abs());
      pen.color = Color.lerp(_peach, _mint, u)!;
      canvas.drawLine(Offset(x, y - a), Offset(x, y + a), pen);
    }
  }

  @override
  bool shouldRepaint(_Wave old) => phase != old.phase;
}

class Studio extends StatelessWidget {
  final ValueChanged<int>? go;
  final VoidCallback? classic;
  const Studio({super.key, this.go, this.classic});
  @override
  Widget build(BuildContext context) {
    final home = go != null;
    void visit(int mode) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => Lab(mode)));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Lagoon(
        child: Theme(
          data: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: _green,
              primary: _green,
            ),
            fontFamily: 'AppFont',
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 118),
                  children: [
                    Row(
                      children: [
                        if (!home) const BackButton(),
                        const Expanded(
                          child: Text(
                            'شاویکس  /  تالاب',
                            style: TextStyle(
                              color: _ink,
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (classic != null)
                          IconButton(
                              tooltip: 'همهٔ امکانات خانهٔ قبلی',
                              icon: const Icon(Icons.dashboard_outlined),
                              onPressed: classic),
                        if (home)
                          IconButton(
                            tooltip: 'خانهٔ کهکشانی',
                            onPressed: () {
                              Store.setGalaxyView(true);
                              Store.setTheme('space');
                            },
                            icon: const Icon(Icons.auto_awesome_rounded),
                          ),
                        if (home)
                          IconButton(
                            tooltip: 'پروفایل',
                            onPressed: () => go!(5),
                            icon: const Icon(Icons.account_circle_outlined),
                          ),
                      ],
                    ),
                    ValueListenableBuilder<int>(
                      valueListenable: Store.tick,
                      builder: (_, v, c) => Text(
                        '${Store.streak} روز پیاپی    •    ${Store.todayXp} امتیاز امروز',
                        style: const TextStyle(color: _green),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(21),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        gradient: const LinearGradient(
                          colors: [Color(0xff102f47), Color(0xff066d64)],
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'صدای تو، به دو زبان',
                            style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            'فارسی یا انگلیسی بگو و هر دو متن را ببین.',
                            style: TextStyle(color: Colors.white),
                          ),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 4),
                            duration: const Duration(milliseconds: 1700),
                            builder: (_, v, c) => CustomPaint(
                              size: const Size(double.infinity, 85),
                              painter: _Wave(v),
                            ),
                          ),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: _mint,
                                  foregroundColor: _ink,
                                ),
                                onPressed: () => visit(-1),
                                icon: const Icon(Icons.mic_rounded),
                                label: const Text('گفتار و ترجمه'),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () =>
                                    Ava.open(context, standalone: true),
                                icon: const Icon(Icons.open_in_new_rounded),
                                label: const Text('آوای مستقل • ۱۱۳'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (home) ...[
                      const SizedBox(height: 14),
                      Frost(
                        Wrap(
                          alignment: WrapAlignment.spaceAround,
                          runSpacing: 10,
                          children: [
                            for (final entry in [
                              (1, Icons.style_outlined, 'واژه‌ها'),
                              (2, Icons.movie_outlined, 'سریال'),
                              (3, Icons.school_outlined, 'مهارت‌ها'),
                              (4, Icons.groups_outlined, 'کلاس'),
                            ])
                              InkWell(
                                onTap: () => go!(entry.$1),
                                child: SizedBox(
                                  width: 66,
                                  child: Column(
                                    children: [
                                      Icon(entry.$2, color: _green),
                                      Text(entry.$3),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        'کارگاه گفتار',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    LayoutBuilder(
                      builder: (_, box) => Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          for (final (i, a) in activities.indexed)
                            SizedBox(
                              width: box.maxWidth >= 660
                                  ? (box.maxWidth - 12) / 2
                                  : box.maxWidth,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(26),
                                  onTap: () => visit(i),
                                  child: Frost(
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: [
                                            _mint,
                                            _lavender,
                                            _peach,
                                          ][i % 3],
                                          foregroundColor: _ink,
                                          child: Icon(a.$1),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                a.$2,
                                                style: const TextStyle(
                                                  color: _ink,
                                                  fontWeight: FontWeight.w900,
                                                  fontSize: 16,
                                                ),
                                              ),
                                              Text(
                                                a.$3,
                                                style: const TextStyle(
                                                  color: _ink,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: _green,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'برای استفادهٔ اول، مدل‌های زبان انتخابی را در آوا دریافت کن. پردازش گفتار و ترجمه روی دستگاه انجام می‌شود.',
                      style: TextStyle(color: _ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Lab extends StatefulWidget {
  final int mode;
  const Lab(this.mode, {super.key});
  @override
  State<Lab> createState() => _LabState();
}

class _LabState extends State<Lab> {
  int get m => widget.mode;
  static const topics = [
    ['ticket', 'train', 'late'],
    ['friend', 'coffee', 'rain'],
    ['phone', 'lost', 'street'],
    ['school', 'book', 'morning'],
    ['park', 'dog', 'happy'],
    ['dinner', 'family', 'home'],
  ];
  final turns = <PairText>[];
  final deck = <Map<String, dynamic>>[];
  late final String keyName;
  int topic = 0;
  String origin = 'fa';
  bool loaded = false, reveal = false;
  PairText? attempt;
  String get words => topics[topic].join('  •  ');
  int get now => DateTime.now().millisecondsSinceEpoch;
  @override
  void initState() {
    super.initState();
    keyName = 'ava_cards_v1_${Cloud.ready ? Cloud.userId : ""}';
    load();
  }

  @override
  void dispose() {
    Voice.stop();
    super.dispose();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    for (final s in prefs.getStringList(keyName) ?? <String>[]) {
      final card = jsonDecode(s) as Map<String, dynamic>;
      deck.add(card);
    }
    setState(() => loaded = true);
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(keyName, deck.map(jsonEncode).toList());
  }

  void add(PairText p) {
    if (deck.any((e) => e['en'] == p.en && e['fa'] == p.fa)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('این جمله در جعبه هست.')));
      return;
    }
    setState(() => deck.add({'en': p.en, 'fa': p.fa, 'due': 0, 'level': 0}));
    save();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('به جعبهٔ جمله‌ها اضافه شد.')));
  }

  Future<void> capture(
    String lang, {
    bool test = false,
    String seed = '',
    String prompt = '',
  }) async {
    final p = await Ava.open(
      context,
      lang: lang,
      seed: seed,
      prompt: prompt,
      locked: true,
      spoken: test,
    );
    if (!mounted || p == null) return;
    if (m == 2 && !test) {
      add(p);
      return;
    }
    setState(() {
      if (test && m != 4) {
        attempt = p;
        reveal = true;
      } else if (turns.isEmpty) origin = lang;
      turns.add(p);
    });
  }

  Widget action(
    String text,
    VoidCallback tap, [
    IconData icon = Icons.mic_rounded,
  ]) =>
      FilledButton.tonalIcon(
        onPressed: tap,
        icon: Icon(icon),
        label: Text(text),
      );
  Widget pair(PairText p, {String title = '', bool bookmark = true}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title.isNotEmpty)
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              SelectableText(
                p.en,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 19, height: 1.6),
              ),
              SelectableText(
                p.fa,
                style: const TextStyle(fontSize: 16, height: 1.8),
              ),
              Wrap(
                children: [
                  IconButton(
                    tooltip: 'پخش انگلیسی',
                    onPressed: () => Voice.say(p.en),
                    icon: const Icon(Icons.volume_up_outlined),
                  ),
                  if (bookmark)
                    IconButton(
                      tooltip: 'ذخیره روی این دستگاه',
                      onPressed: () => add(p),
                      icon: const Icon(Icons.bookmark_add_outlined),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
  Widget feedback(String ref, String actual) {
    final tokens = TextMatch.words(ref), ok = TextMatch.align(ref, actual);
    final score = (TextMatch.alignScore(ref, actual) * 100).round();
    return Column(
      children: [
        Text('پوشش واژه‌های مرجع به ترتیب • $score٪'),
        Wrap(
          textDirection: TextDirection.ltr,
          spacing: 5,
          children: [
            for (final (i, w) in tokens.indexed)
              Chip(
                label: Text(w),
                avatar: Icon(
                  ok[i] ? Icons.check : Icons.close,
                  color: ok[i] ? Colors.teal : Colors.deepOrange,
                ),
              ),
          ],
        ),
        const Text(
          'این عدد فقط تطابق متن را نشان می‌دهد. تلفظ و درستی معنا را جداگانه بررسی کن.',
        ),
      ],
    );
  }

  Widget review() {
    final due = deck.where((c) => c['due'] <= now).toList();
    if (due.isEmpty)
      return Text(
        deck.isEmpty
            ? 'یک جمله ضبط کن و اولین کارت را بساز.'
            : 'مرور امروز تمام شد. برای مدیریت کارت‌ها فهرست را باز کن.',
      );
    final c = due.first;
    final ref = PairText(c['en'], c['fa']);
    void grade(bool good) {
      setState(() {
        final level = good ? math.min(5, (c['level'] as int) + 1) : 0;
        c['level'] = level;
        c['due'] = now +
            Duration(minutes: [10, 1440, 4320, 10080, 20160, 43200][level])
                .inMilliseconds;
        deck
          ..remove(c)
          ..add(c);
        reveal = false;
        attempt = null;
      });
      save();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${due.length} کارت آماده • معادل انگلیسی را بگو'),
        Text(
          ref.fa,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        if (!reveal) ...[
          action(
            'پاسخ انگلیسی',
            () => capture('en', test: true, prompt: ref.fa),
          ),
          TextButton(
            onPressed: () => setState(() => reveal = true),
            child: const Text('نمایش جواب'),
          ),
        ],
        if (reveal) ...[
          pair(ref, title: 'مرجع', bookmark: false),
          if (attempt != null) ...[
            pair(attempt!, title: 'پاسخ تو', bookmark: false),
            feedback(ref.en, attempt!.en),
          ],
          Wrap(
            spacing: 8,
            children: [
              action('۱۰ دقیقه بعد', () => grade(false), Icons.refresh),
              action('بلدم', () => grade(true), Icons.check),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = turns.lastOrNull;
    final fa = m != 3 || turns.length.isEven;
    return Scaffold(
      appBar: AppBar(
        title: Text(m < 0 ? 'گفتار و ترجمه' : activities[m].$2),
        actions: [
          if (turns.isNotEmpty)
            IconButton(
              tooltip: 'شروع دوباره',
              icon: const Icon(Icons.restart_alt),
              onPressed: () => setState(() {
                turns.clear();
                attempt = null;
                reveal = false;
              }),
            ),
        ],
      ),
      body: !loaded
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    if (m >= 0)
                      Text(
                        activities[m].$3,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (m == 2) ...[
                      review(),
                      ExpansionTile(
                        title: Text('کارت‌های این دستگاه • ${deck.length}'),
                        children: [
                          for (final c in deck)
                            ListTile(
                              title: Text(c['en']),
                              subtitle: Text(
                                '${c["fa"]}\n${c["due"] == 0 ? "آماده" : DateTime.fromMillisecondsSinceEpoch(c["due"]).toString().substring(0, 16)}',
                              ),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () {
                                  setState(() {
                                    deck.remove(c);
                                    attempt = null;
                                    reveal = false;
                                  });
                                  save();
                                },
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (m < 0 || m == 2 || ((m == 0 || m == 1) && last == null))
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final lang in ['fa', 'en'])
                            action(
                              '${m == 2 ? "کارت جدید • " : ""}${lang == "fa" ? "فارسی" : "انگلیسی"}',
                              () => capture(
                                lang,
                                prompt: m == 1
                                    ? 'جمله‌ای کوتاه برای ترجمهٔ برگشتی وارد کن.'
                                    : '',
                              ),
                            ),
                        ],
                      ),
                    if (m == 0 && last != null) ...[
                      Text(last.fa),
                      action(
                        'گوش بده',
                        () => Voice.say(last.en),
                        Icons.headphones,
                      ),
                      action(
                        'تکرار از حافظه',
                        () => capture('en', test: true, prompt: last.fa),
                      ),
                      if (attempt != null) ...[
                        pair(last, title: 'مرجع'),
                        pair(attempt!, title: 'تکرار تو'),
                        feedback(last.en, attempt!.en),
                      ],
                    ],
                    if (m == 1 && last != null) ...[
                      pair(turns.first, title: 'مرحلهٔ اول'),
                      if (turns.length == 1)
                        Wrap(
                          spacing: 8,
                          children: [
                            if (origin == 'fa')
                              action(
                                'انگلیسی به فارسی',
                                () => capture(
                                  'en',
                                  seed: last.en,
                                  prompt: 'ترجمه را بررسی و به شاویکس برگردان.',
                                ),
                                Icons.swap_horiz,
                              ),
                            if (origin == 'en')
                              action(
                                'فارسی به انگلیسی',
                                () => capture(
                                  'fa',
                                  seed: last.fa,
                                  prompt: 'ترجمه را بررسی و به شاویکس برگردان.',
                                ),
                                Icons.swap_horiz,
                              ),
                          ],
                        )
                      else ...[
                        pair(last, title: 'مرحلهٔ دوم'),
                        if (origin == 'en') feedback(turns.first.en, last.en),
                        Text(
                          origin == 'fa'
                              ? 'دو نسخهٔ فارسی را بخوان. زمان فعل یا منظور گوینده تغییر کرده؟'
                              : 'دو نسخهٔ انگلیسی را مقایسه کن. آیا معنی جمله حفظ شده؟',
                        ),
                      ],
                    ],
                    if (m == 3)
                      action(
                        fa ? 'نفر اول • فارسی' : 'نفر دوم • انگلیسی',
                        () => capture(
                          fa ? 'fa' : 'en',
                          prompt: last == null
                              ? 'مکالمه را شروع کن'
                              : fa
                                  ? last.fa
                                  : last.en,
                        ),
                      ),
                    if (m == 4) ...[
                      Text(
                        words,
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          action(
                            'روایت انگلیسی',
                            () => capture('en', test: true, prompt: words),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              topic = (topic + 1) % topics.length;
                              turns.clear();
                            }),
                            child: const Text('سه واژهٔ بعدی'),
                          ),
                        ],
                      ),
                    ],
                    if (m < 0 || m >= 3)
                      for (final (i, p) in turns.indexed.toList().reversed) ...[
                        if (m == 4)
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final w in topics[topic])
                                Chip(
                                  label: Text(w),
                                  avatar: Icon(
                                    TextMatch.words(p.en).contains(w)
                                        ? Icons.check
                                        : Icons.close,
                                  ),
                                ),
                            ],
                          ),
                        pair(
                          p,
                          title: m == 3
                              ? (i.isEven ? 'نفر اول' : 'نفر دوم')
                              : 'تلاش ${i + 1}',
                        ),
                      ],
                  ],
                ),
              ),
            ),
    );
  }
}
