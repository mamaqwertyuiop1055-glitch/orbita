import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';

// Вставьте свои данные из Supabase
const url = 'https://vowutamdksyqpfubgcjv.supabase.co';
const apiKey = 'sb_publishable_Vw2oxQjQ1g6IwTpTNurAtA_zambIkEY';

const staffApp = bool.fromEnvironment('STAFF');
const card = Color(0xFF141414), pill = Color(0xFF1C1C1E), soft = Color(0xFF8E8E93);
String token = '';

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
  } catch (_) {
    throw 'Нет связи с банком';
  } finally {
    c.close();
  }
}

void main() => runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
        colorScheme: const ColorScheme.dark(primary: Colors.white, onPrimary: Colors.black, surface: Colors.black),
        scaffoldBackgroundColor: Colors.black,
        splashFactory: NoSplash.splashFactory),
    home: const Bank()));

class Bank extends StatefulWidget {
  const Bank({super.key});
  @override
  State<Bank> createState() => _BankState();
}

class _BankState extends State<Bank> {
  Map? data;
  bool busy = false;

  void say(Object t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$t')));

  Future<void> run(String a, [Map p = const {}]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final r = await api(a, p);
      if (a == 'login') {
        if ((r['role'] != 'client') != staffApp) throw 'Это вход для другого приложения';
        token = r['token'];
      }
      data = await api('home');
    } catch (e) {
      if ('$e' == 'Войдите заново') data = null;
      if (mounted) say(e);
    }
    if (mounted) setState(() => busy = false);
  }

  /// Шторка с полями ввода; возвращает null, если закрыли.
  Future<List<String>?> ask(String title, List<String> labels) {
    final v = List.filled(labels.length, '');
    return showModalBottomSheet<List<String>>(
        context: context,
        isScrollControlled: true,
        backgroundColor: card,
        builder: (c) => Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(c).bottom + 30),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              for (var i = 0; i < labels.length; i++) input(labels[i], (s) => v[i] = s.trim()),
              const SizedBox(height: 14),
              button('Готово', () => Navigator.pop(c, v)),
            ])));
  }

  Widget input(String hint, ValueChanged<String> f) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
          onChanged: f,
          autocorrect: false,
          obscureText: hint.startsWith('Пароль'),
          keyboardType: hint == 'Сумма' ? TextInputType.number : null,
          decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: pill,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none))));

  Widget button(String t, VoidCallback f) => FilledButton(onPressed: busy ? null : f, child: Text(t));

  Widget tile(String a, String b, {Widget? end, VoidCallback? tap}) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22)),
      child: ListTile(title: Text(a), subtitle: Text(b, style: const TextStyle(color: soft)), trailing: end, onTap: tap));

  Widget head(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(t, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)));

  Widget hero(String label, String value, String foot) => Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(colors: [Color(0xFF6A4CFF), Color(0xFFFF5F8F), Color(0xFFFFA45C)])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label),
        Text(value, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800)),
        const SizedBox(height: 18),
        Text(foot, style: const TextStyle(letterSpacing: 1.5)),
      ]));

  Future<void> money(String kind) async {
    final v = await ask(kind == 'deposit' ? 'Пополнить' : 'Вывести', ['Сумма', 'Телефон или Telegram']);
    if (v != null) run('request', {'kind': kind, 'amount': int.tryParse(v[0]), 'contact': v[1]});
  }

  List<Widget> client(Map d) => [
        hero(d['name'], '${d['balance']} R', '${d['card']}'.replaceAllMapped(RegExp('.{4}'), (m) => '${m[0]} ')),
        if (d['frozen'] != null) tile('Счёт заморожен', d['frozen']),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
          button('Пополнить', () => money('deposit')),
          button('Перевести', () async {
            final v = await ask('Перевод по номеру карты', ['Номер карты', 'Сумма']);
            if (v != null) run('transfer', {'card': v[0], 'amount': int.tryParse(v[1])});
          }),
          button('Вывести', () => money('withdraw')),
        ]),
        head('Заявки'),
        for (final r in d['requests'])
          tile('${r['kind'] == 'deposit' ? 'Пополнение' : 'Вывод'} · ${r['amount']} R',
              {'wait': 'Ждёт сотрудника', 'done': 'Выполнена', 'no': 'Отклонена: ${r['note'] ?? ''}'}[r['status']]!),
        head('История'),
        for (final o in d['ops'])
          tile(o['title'], '${o['at']}'.substring(0, 10), end: Text('${o['sum'] > 0 ? '+' : ''}${o['sum']} R')),
      ];

  List<Widget> staff(Map d) {
    final boss = d['role'] == 'manager';
    return [
      hero('Всего на счетах', '${d['total']} R', boss ? 'МЕНЕДЖЕР' : 'СОТРУДНИК'),
      const SizedBox(height: 12),
      Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
        button('Открыть счёт', () async {
          final v = await ask('Новый клиент', ['Учебный ID (выдуманный)', 'Имя', 'Пароль']);
          if (v != null) run('open', {'login': v[0], 'name': v[1], 'pass': v[2]});
        }),
        if (boss)
          button('Нанять', () async {
            final v = await ask('Новый сотрудник', ['Логин', 'Имя', 'Пароль']);
            if (v != null) run('hire', {'login': v[0], 'name': v[1], 'pass': v[2]});
          }),
        if (boss)
          button('Лимит', () async {
            final v = await ask('Лимит одного перевода', ['Сумма']);
            if (v != null) run('limit', {'amount': int.tryParse(v[0])});
          }),
      ]),
      head('Заявки'),
      for (final r in d['requests'])
        tile('${r['kind'] == 'deposit' ? 'Пополнить' : 'Вывести'} ${r['amount']} R · ${r['name']}', 'Связь: ${r['contact']}',
            end: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.check_rounded), onPressed: () => run('decide', {'id': r['id'], 'ok': true})),
              IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () async {
                    final v = await ask('Отклонить', ['Причина']);
                    if (v != null) run('decide', {'id': r['id'], 'ok': false, 'note': v[0]});
                  }),
            ])),
      head(boss ? 'Люди' : 'Клиенты'),
      for (final u in d['users'])
        tile('${u['name']} · ${u['login']}',
            u['role'] == 'client'
                ? '${u['balance']} R · ${u['card']}${u['frozen'] == null ? '' : '\nЗаморожен: ${u['frozen']}'}'
                : '${u['role']}${u['active'] ? '' : ' · отключён'}', tap: () async {
          if (u['role'] == 'staff') run('fire', {'id': u['id']});
          if (u['role'] == 'client') {
            final v = await ask('Заморозка (пусто = разморозить)', ['Причина']);
            if (v != null) run('freeze', {'id': u['id'], 'note': v[0]});
          }
        }),
      head('Крупные операции'),
      for (final s in d['suspicious']) tile('${s['amount']} R', s['name']),
      if (boss) head('Журнал'),
      if (boss) for (final j in d['journal']) tile(j['who'], j['what']),
    ];
  }

  String login = '', pass = '';

  @override
  Widget build(BuildContext context) {
    final d = data;
    return Scaffold(
        body: SafeArea(
            child: RefreshIndicator(
                onRefresh: () async {
                  if (d != null) await run('home');
                },
                child: ListView(padding: const EdgeInsets.all(16), physics: const AlwaysScrollableScrollPhysics(), children: [
                  Text(staffApp ? 'Орбита · Команда' : 'Орбита', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                  const Text('учебный банк · деньги выдуманные', style: TextStyle(color: soft)),
                  const SizedBox(height: 16),
                  if (busy) const LinearProgressIndicator(),
                  if (d == null) ...[
                    input(staffApp ? 'Логин' : 'Учебный ID', (s) => login = s.trim()),
                    input('Пароль', (s) => pass = s),
                    const SizedBox(height: 14),
                    button('Войти', () => run('login', {'login': login, 'pass': pass})),
                  ] else ...[
                    ...staffApp ? staff(d) : client(d),
                    TextButton(
                        onPressed: () => setState(() {
                              data = null;
                              token = '';
                            }),
                        child: const Text('Выйти')),
                  ],
                ]))));
  }
}
