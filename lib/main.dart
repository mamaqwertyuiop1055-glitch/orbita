import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

const url = 'https://vowutamdksyqpfubgcjv.supabase.co';
const apiKey = 'sb_publishable_Vw2oxQjQ1g6IwTpTNurAtA_zambIkEY';

const staffApp = bool.fromEnvironment('STAFF');
const panel = Color(0xFF17161F), pill = Color(0xFF242230), soft = Color(0xFF9895A6);
const accent = Color(0xFF9B7BFF);
const skins = [
  [Color(0xFF6A4CFF), Color(0xFFFF5F8F)],
  [Color(0xFF0F2A4A), Color(0xFF2FD3C6)],
  [Color(0xFFFF8A4C), Color(0xFF7A1F6B)],
];

/// Сессия и настройки хранятся в папке приложения.
final store = File('${Directory.systemTemp.parent.path}/Documents/session.json');
String token = '';
int skin = 0;
bool hidden = false;

void save() {
  try {
    store.writeAsStringSync(jsonEncode({'token': token, 'skin': skin, 'hidden': hidden}));
  } catch (_) {}
}

Future<Map> api(String a, [Map p = const {}]) async {
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final q = await c.postUrl(Uri.parse('$url/rest/v1/rpc/api'));
    q.headers.set('apikey', apiKey);
    q.headers.contentType = ContentType.json;
    q.add(utf8.encode(jsonEncode({'a': a, 't': token, 'p': p})));
    final r = await q.close().timeout(const Duration(seconds: 20));
    final j = jsonDecode(await utf8.decodeStream(r));
    if (r.statusCode != 200) throw '${j['message']}';
    if (j['error'] != null) throw '${j['error']}';
    return j;
  } on String {
    rethrow;
  } catch (e) {
    throw 'Нет связи с банком';
  } finally {
    c.close();
  }
}

void main() {
  try {
    final s = jsonDecode(store.readAsStringSync());
    token = s['token'] ?? '';
    skin = s['skin'] ?? 0;
    hidden = s['hidden'] ?? false;
  } catch (_) {}
  runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorScheme: const ColorScheme.dark(primary: accent, onPrimary: Colors.white, surface: Color(0xFF0C0B11)),
          scaffoldBackgroundColor: const Color(0xFF0C0B11),
          splashFactory: NoSplash.splashFactory),
      home: const Bank()));
}

String last4(Object? c) => '•• ${'$c'.substring('$c'.length - 4)}';
String spaced(Object? c) => '$c'.replaceAllMapped(RegExp('.{4}'), (m) => '${m[0]} ');
String sum(Object? n) => '$n'.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ' ');

class Bank extends StatefulWidget {
  const Bank({super.key});
  @override
  State<Bank> createState() => _BankState();
}

class _BankState extends State<Bank> with WidgetsBindingObserver {
  Map? data;
  bool busy = false, show = false;
  int tab = 0;
  String login = '', pass = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (token.isNotEmpty) run('home');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && token.isNotEmpty) run('home');
  }

  void say(Object t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$t')));

  void logout() => setState(() {
        data = null;
        token = '';
        tab = 0;
        save();
      });

  Future<bool> run(String a, [Map p = const {}]) async {
    if (busy) return false;
    setState(() => busy = true);
    var ok = false;
    try {
      final r = await api(a, p);
      if (a == 'login') {
        if ((r['role'] != 'client') != staffApp) throw 'Это вход для другого приложения';
        token = r['token'];
        save();
      }
      ok = true;
      data = a == 'home' ? r : await api('home');
    } catch (e) {
      if ('$e' == 'Войдите заново') logout();
      if (mounted) say(e);
    }
    if (mounted) setState(() => busy = false);
    return ok;
  }

  Future<T?> sheet<T>(Widget Function(BuildContext) body) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      builder: (c) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.viewInsetsOf(c).bottom + 34), child: body(c)));

  Widget input(String hint, ValueChanged<String> f) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
          onChanged: f,
          autocorrect: false,
          obscureText: hint.startsWith('Пароль'),
          keyboardType: hint == 'Сумма' || hint == 'Номер карты' ? TextInputType.number : null,
          decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: pill,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none))));

  Widget big(String t, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
          width: double.infinity,
          height: 54,
          child: FilledButton(
              onPressed: busy ? null : f,
              style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
              child: Text(t, style: const TextStyle(fontSize: 16)))));

  Widget title(String t) => Text(t, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w800));

  Future<List<String>?> ask(String t, List<String> labels) {
    final v = List.filled(labels.length, '');
    return sheet<List<String>>((c) => Column(children: [
          title(t),
          for (var i = 0; i < labels.length; i++) input(labels[i], (s) => v[i] = s.trim()),
          big('Продолжить', () => Navigator.pop(c, v)),
        ]));
  }

  Widget block(String? t, List<Widget> children) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(26)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (t != null) title(t),
        ...children,
      ]));

  Widget row(IconData i, String a, String b, {Widget? end, VoidCallback? tap}) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(backgroundColor: pill, child: Icon(i, color: accent)),
      title: Text(a),
      subtitle: b.isEmpty ? null : Text(b, style: const TextStyle(color: soft)),
      trailing: end,
      onTap: tap);

  Widget cardFace(Map d, {bool full = false}) => AspectRatio(
      aspectRatio: 1.6,
      child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: skins[skin])),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Орбита', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              Text('УЧЕБНАЯ'),
            ]),
            const Spacer(),
            Text(full ? spaced(d['card']) : last4(d['card']),
                style: const TextStyle(fontSize: 20, letterSpacing: 1.5)),
            Text(d['name']),
          ])));

  void openCard(Map d) {
    show = false;
    sheet((c) => StatefulBuilder(
        builder: (c, set) => Column(children: [
              cardFace(d, full: show),
              TextButton(onPressed: () => set(() => show = !show), child: Text(show ? 'Скрыть номер' : 'Показать номер')),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < skins.length; i++)
                  GestureDetector(
                      onTap: () {
                        set(() => skin = i);
                        setState(save);
                      },
                      child: Container(
                          width: 46,
                          height: 46,
                          margin: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              gradient: LinearGradient(colors: skins[i]),
                              border: Border.all(width: 2, color: skin == i ? Colors.white : Colors.transparent)))),
              ]),
              row(Icons.account_balance_wallet_outlined, '${sum(d['balance'])} R', 'Счёт карты'),
              row(Icons.shield_outlined, d['frozen'] == null ? 'Счёт активен' : 'Счёт заморожен', d['frozen'] ?? ''),
            ])));
  }

  Future<void> transfer() async {
    final balance = data!['balance'] as int;
    final to = TextEditingController(), amount = TextEditingController();
    final yes = await sheet<bool>((c) => StatefulBuilder(builder: (c, set) {
          final n = int.tryParse(amount.text) ?? 0;
          final ok = n > 0 && n <= balance && to.text.replaceAll(' ', '').length == 16;
          Widget box(String label, Widget child) => block(null, [Text(label, style: const TextStyle(color: soft)), child]);
          return Column(children: [
            title('Перевод по карте'),
            TextField(
                controller: amount,
                onChanged: (_) => set(() {}),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(hintText: '0 R', border: InputBorder.none)),
            Text(n > balance ? 'Недостаточно средств' : 'Комиссия 0 R',
                style: TextStyle(color: n > balance ? Colors.redAccent : soft)),
            box('Откуда', Text('${sum(balance)} R · ${last4(data!['card'])}', style: const TextStyle(fontSize: 20))),
            box(
                'Куда',
                TextField(
                    controller: to,
                    onChanged: (_) => set(() {}),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(hintText: 'Номер карты, 16 цифр', border: InputBorder.none))),
            Wrap(spacing: 8, children: [
              for (final q in [100, 500, 1000, balance])
                ActionChip(
                    label: Text(q == balance ? 'Вся сумма' : '${sum(q)} R'),
                    onPressed: () => set(() => amount.text = '$q'))
            ]),
            Padding(
                padding: const EdgeInsets.only(top: 14),
                child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                        onPressed: ok ? () => Navigator.pop(c, true) : null, child: Text('Перевести ${sum(n)} R')))),
          ]);
        }));
    final n = int.tryParse(amount.text);
    final card = to.text.replaceAll(' ', '');
    if (yes == true && await run('transfer', {'card': card, 'amount': n})) {
      done('Перевод доставлен', amount: '${sum(n)} R', note: 'На карту ${last4(card)}', again: transfer);
    }
  }

  Future<void> request(String kind) async {
    final v = await ask(kind == 'deposit' ? 'Пополнить' : 'Вывести', ['Сумма', 'Телефон или Telegram']);
    if (v == null) return;
    if (await run('request', {'kind': kind, 'amount': int.tryParse(v[0]), 'contact': v[1]})) done('Заявка отправлена');
  }

  void done(String t, {String? amount, String? note, VoidCallback? again}) {
    if (!mounted) return;
    sheet((c) => Column(children: [
          Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [accent, Color(0xFFFF5F8F)])),
              child: const Icon(Icons.rocket_launch_rounded, size: 46)),
          const SizedBox(height: 16),
          title(t),
          if (amount != null) Text(amount, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
          if (note != null) Text(note, style: const TextStyle(color: soft)),
          if (again != null)
            TextButton(
                onPressed: () {
                  Navigator.pop(c);
                  again();
                },
                child: const Text('Перевести ещё')),
          big('На главную', () => Navigator.pop(c)),
        ]));
  }

  String day(DateTime d) {
    final now = DateTime.now();
    final diff = DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inHours;
    return diff < 12 ? 'Сегодня' : diff < 36 ? 'Вчера' : '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
  }

  Widget opRow(Map o) {
    final at = DateTime.parse(o['at']).toLocal();
    final n = o['sum'] as int;
    final money = '${n > 0 ? '+' : '−'}${sum(n.abs())} R';
    return row(n > 0 ? Icons.south_west : Icons.north_east, o['title'], day(at),
        end: Text(money, style: TextStyle(fontSize: 16, color: n > 0 ? const Color(0xFF5BE3A8) : Colors.white)),
        tap: () => sheet((c) => Column(children: [
              title(o['title']),
              Text(money, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
              block('Подробности', [
                row(Icons.event, 'Дата и время', '${day(at)}, ${at.hour}:${at.minute.toString().padLeft(2, '0')}'),
                row(Icons.check_circle_outline, 'Статус', 'Выполнено'),
              ]),
              big('Понятно', () => Navigator.pop(c)),
            ])));
  }

  List<Widget> feed(List ops) {
    final now = DateTime.now();
    var spent = 0, got = 0;
    final days = <String, List<Widget>>{};
    for (final o in ops) {
      final at = DateTime.parse(o['at']).toLocal();
      final n = o['sum'] as int;
      if (at.month == now.month && at.year == now.year) n > 0 ? got += n : spent -= n;
      days.putIfAbsent(day(at), () => []).add(opRow(o));
    }
    return [
      block(null, [
        const Text('Расходы за месяц', style: TextStyle(color: soft)),
        title('${sum(spent)} R'),
        Text('+${sum(got)} R зачислений', style: const TextStyle(color: Color(0xFF5BE3A8))),
      ]),
      for (final e in days.entries) block(e.key, e.value),
    ];
  }

  void profile(Map d) {
    final name = d['name'] ?? (d['role'] == 'manager' ? 'Менеджер' : 'Сотрудник');
    sheet((c) => Column(children: [
          CircleAvatar(radius: 44, backgroundColor: accent, child: Text('$name'.substring(0, 1), style: const TextStyle(fontSize: 36))),
          const SizedBox(height: 10),
          title('$name'),
          if (d['card'] != null)
            block('Мои данные', [
              row(Icons.credit_card, last4(d['card']), 'Учебная карта'),
              row(Icons.shield_outlined, d['frozen'] == null ? 'Счёт активен' : 'Счёт заморожен', d['frozen'] ?? ''),
            ]),
          big('Выйти из аккаунта', () {
            Navigator.pop(c);
            logout();
          }),
        ]));
  }

  Widget action(IconData i, String t, VoidCallback f) => Expanded(
      child: GestureDetector(
          onTap: f,
          child: Container(
              margin: const EdgeInsets.all(4),
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(color: pill, borderRadius: BorderRadius.circular(20)),
              child: Column(children: [Icon(i), const SizedBox(height: 6), Text(t)]))));

  List<Widget> client(Map d) {
    final requests = [
      for (final r in d['requests'])
        row(r['status'] == 'wait' ? Icons.schedule : r['status'] == 'done' ? Icons.check : Icons.close,
            '${r['kind'] == 'deposit' ? 'Пополнение' : 'Вывод'} · ${sum(r['amount'])} R',
            r['status'] == 'wait' ? 'Ждёт сотрудника' : r['status'] == 'done' ? 'Выполнена' : 'Отклонена: ${r['note'] ?? ''}')
    ];
    if (tab == 1) return feed(d['ops']);
    if (tab == 2) return [block('Заявки', requests)];
    return [
      const Text('В кошельке', style: TextStyle(color: soft)),
      Row(children: [
        Text(hidden ? '••••••' : '${sum(d['balance'])} R', style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800)),
        const Spacer(),
        IconButton(
            onPressed: () => setState(() {
                  hidden = !hidden;
                  save();
                }),
            icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined)),
      ]),
      GestureDetector(onTap: () => openCard(d), child: cardFace(d)),
      const SizedBox(height: 8),
      Row(children: [
        action(Icons.add, 'Пополнить', () => request('deposit')),
        action(Icons.arrow_forward, 'Перевести', transfer),
        action(Icons.arrow_upward, 'Вывести', () => request('withdraw')),
      ]),
      if (d['frozen'] != null) block(null, [row(Icons.lock_outline, 'Счёт заморожен', d['frozen'])]),
      block('История', d['ops'].isEmpty ? [const Text('Пока пусто', style: TextStyle(color: soft))] : [for (final o in d['ops'].take(3)) opRow(o)]),
    ];
  }

  Future<void> create(String a, String t) async {
    final v = await ask(t, ['Логин', 'Имя', 'Пароль (от 6 знаков)']);
    if (v != null && await run(a, {'login': v[0], 'name': v[1], 'pass': v[2]})) done('Готово');
  }

  List<Widget> staff(Map d) {
    final boss = d['role'] == 'manager';
    if (tab == 1) {
      return [
        big('Открыть счёт', () => create('open', 'Новый клиент')),
        if (boss) big('Нанять сотрудника', () => create('hire', 'Новый сотрудник')),
        block(boss ? 'Люди' : 'Клиенты', [
          for (final u in d['users'])
            row(u['role'] == 'client' ? Icons.person_outline : Icons.badge_outlined, '${u['name']} · ${u['login']}',
                u['role'] == 'client'
                    ? '${sum(u['balance'])} R · ${spaced(u['card'])}${u['frozen'] == null ? '' : '\nЗаморожен: ${u['frozen']}'}'
                    : '${u['role']}${u['active'] ? '' : ' · отключён'}', tap: () async {
              if (u['role'] == 'client') {
                final v = await ask('Заморозка (пусто = разморозить)', ['Причина']);
                if (v != null) run('freeze', {'id': u['id'], 'note': v[0]});
              } else if (boss && u['role'] == 'staff') {
                run('fire', {'id': u['id']});
              }
            })
        ]),
      ];
    }
    if (tab == 2) {
      return [
        block('Всего на счетах', [title('${sum(d['total'] ?? 0)} R')]),
        if (boss)
          big('Лимит перевода', () async {
            final v = await ask('Лимит одного перевода', ['Сумма']);
            if (v != null) run('limit', {'amount': int.tryParse(v[0])});
          }),
        block('Крупные операции', [for (final s in d['suspicious']) row(Icons.warning_amber, '${sum(s['amount'])} R', s['name'])]),
        if (boss) block('Журнал', [for (final j in d['journal']) row(Icons.history, j['who'], j['what'])]),
      ];
    }
    return [
      block('Заявки', [
        if (d['requests'].isEmpty) const Text('Новых нет', style: TextStyle(color: soft)),
        for (final r in d['requests'])
          row(r['kind'] == 'deposit' ? Icons.add : Icons.arrow_upward, '${sum(r['amount'])} R · ${r['name']}', '${r['contact']}',
              end: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.check), onPressed: () => run('decide', {'id': r['id'], 'ok': true})),
                IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () async {
                      final v = await ask('Отклонить', ['Причина']);
                      if (v != null) run('decide', {'id': r['id'], 'ok': false, 'note': v[0]});
                    }),
              ]))
      ])
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = data;
    final tabs = staffApp
        ? [(Icons.inbox_outlined, 'Заявки'), (Icons.people_outline, 'Клиенты'), (Icons.account_balance_outlined, 'Банк')]
        : [(Icons.home_rounded, 'Главная'), (Icons.receipt_long_outlined, 'История'), (Icons.schedule, 'Заявки')];
    return Scaffold(
        body: Container(
            decoration: const BoxDecoration(
                gradient: RadialGradient(center: Alignment(-.6, -1), radius: 1.2, colors: [Color(0xFF2B1D5C), Color(0xFF0C0B11)])),
            child: SafeArea(
                child: RefreshIndicator(
                    onRefresh: () async {
                      if (token.isNotEmpty) await run('home');
                    },
                    child: ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
                      Row(children: [
                        Text(staffApp ? 'Орбита Команда' : 'Орбита', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                        const Spacer(),
                        if (d != null) IconButton(onPressed: () => profile(d), icon: const Icon(Icons.account_circle, size: 32)),
                      ]),
                      const Text('учебный банк · деньги выдуманные', style: TextStyle(color: soft)),
                      SizedBox(height: 16, child: busy ? const Center(child: LinearProgressIndicator()) : null),
                      if (d != null)
                        ...staffApp ? staff(d) : client(d)
                      else if (token.isNotEmpty) ...[
                        big('Повторить', () => run('home')),
                        TextButton(onPressed: logout, child: const Text('Выйти')),
                      ] else ...[
                        input('Логин', (s) => login = s.trim()),
                        input('Пароль', (s) => pass = s),
                        big('Войти', () => run('login', {'login': login, 'pass': pass})),
                      ],
                    ])))),
        bottomNavigationBar: d == null
            ? null
            : NavigationBar(
                backgroundColor: panel,
                indicatorColor: pill,
                selectedIndex: tab,
                onDestinationSelected: (i) => setState(() => tab = i),
                destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.$1), label: t.$2)]));
  }
}
