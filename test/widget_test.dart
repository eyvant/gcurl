import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gcurl/core/build_info.dart';
import 'package:gcurl/core/curl_command.dart';
import 'package:gcurl/core/history_store.dart';
import 'package:gcurl/models/request_spec.dart';
import 'package:gcurl/ui/design.dart';
import 'package:gcurl/ui/history_panel.dart';
import 'package:gcurl/ui/request_editor.dart';

void main() {
  group('parseCurl', () {
    test('simple GET with query params', () {
      final s = parseCurl("curl 'https://example.com/api?a=1&b=hello%20world'");
      expect(s.method, 'GET');
      expect(s.url, 'https://example.com/api');
      expect(s.params.map((p) => '${p.key}=${p.value}'), ['a=1', 'b=hello world']);
      expect(s.followRedirects, isFalse);
    });

    test('POST JSON with headers, combined flags, line continuations', () {
      final s = parseCurl('''curl -sSL -XPOST https://x.io/v1 \\
  -H 'Content-Type: application/json' \\
  -H "Authorization: Bearer abc" \\
  --data-raw '{"name":"x"}' -k''');
      expect(s.method, 'POST');
      expect(s.followRedirects, isTrue);
      expect(s.insecure, isTrue);
      expect(s.bodyType, BodyType.json);
      expect(s.headers.length, 2);
      expect(s.headers[1].value, 'Bearer abc');
    });

    test('form data and basic auth', () {
      final s = parseCurl('curl -u user:pa:ss -d a=1 -d b=2 http://h/');
      expect(s.method, 'POST');
      expect(s.bodyType, BodyType.form);
      expect(s.form.map((e) => e.key), ['a', 'b']);
      expect(s.authType, AuthType.basic);
      expect(s.username, 'user');
      expect(s.password, 'pa:ss');
    });

    test('-G moves data into query', () {
      final s = parseCurl('curl -G https://h/s --data-urlencode "q=a b"');
      expect(s.method, 'GET');
      expect(s.params.single.value, 'a b');
      expect(s.bodyType, BodyType.none);
    });

    test('windows cmd caret continuation', () {
      final s = parseCurl('curl "https://h/x" ^\n  -H "X-A: 1" ^\n  -I');
      expect(s.method, 'HEAD');
      expect(s.headers.single.key, 'X-A');
    });

    test('round trip through toCurl', () {
      final orig = RequestSpec(
        method: 'PUT',
        url: 'https://example.com/items/1',
        headers: [KV(key: 'X-Test', value: "it's \"quoted\"")],
        bodyType: BodyType.json,
        body: '{"a": "b c"}',
        followRedirects: true,
      );
      for (final style in [ShellStyle.posix]) {
        final back = parseCurl(toCurl(orig, style: style));
        expect(back.method, 'PUT', reason: style.name);
        expect(back.url, orig.url);
        expect(back.body, orig.body);
        expect(back.bodyType, BodyType.json);
        expect(back.headers.first.value, "it's \"quoted\"", reason: style.name);
        expect(back.followRedirects, isTrue);
      }
    });
  });

  group('RequestEditor adapts to its card width, not the window', () {
    Future<void> pumpBodyTab(WidgetTester tester, double cardWidth) async {
      tester.view.physicalSize = const Size(1400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppDesign.theme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: cardWidth,
              height: 500,
              child: RequestEditor(
                spec: RequestSpec(bodyType: BodyType.json),
                onChanged: () {},
                lowLevelOptions: false,
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Body'));
      await tester.pumpAndSettle();
    }

    testWidgets('narrow card shows an icon-only Format action', (tester) async {
      await pumpBodyTab(tester, 360);
      expect(find.text('Format'), findsNothing);
      expect(find.byTooltip('Format'), findsOneWidget);
    });

    testWidgets('wide card shows the labelled Format action', (tester) async {
      await pumpBodyTab(tester, 700);
      expect(find.text('Format'), findsOneWidget);
    });
  });

  group('history names', () {
    HistoryEntry entry(int i, {String name = ''}) => HistoryEntry(
          spec: RequestSpec(url: 'https://h/$i'),
          time: DateTime(2026, 1, 1).subtract(Duration(minutes: i)),
          name: name,
        );

    test('name survives a JSON round trip and is optional', () {
      final back = HistoryEntry.fromJson(entry(0, name: 'Send SMS').toJson());
      expect(back.name, 'Send SMS');
      expect(entry(0).toJson().containsKey('name'), isFalse);
      expect(HistoryEntry.fromJson(entry(0).toJson()).isNamed, isFalse);
    });

    test('trim drops the oldest unnamed entries before named ones', () {
      final all = [
        for (var i = 0; i < HistoryStore.maxEntries + 5; i++)
          entry(i, name: i == HistoryStore.maxEntries + 4 ? 'keep' : ''),
      ];
      final trimmed = HistoryStore.trim(all);
      expect(trimmed.length, HistoryStore.maxEntries);
      expect(trimmed.last.name, 'keep');
      expect(trimmed.first.spec.url, 'https://h/0');
    });
  });

  testWidgets('a history row can be named and removed by long-press', (tester) async {
    var removed = false;
    final e = HistoryEntry(
      spec: RequestSpec(method: 'POST', url: 'https://app.example.com/v1/send'),
      time: DateTime.now(),
      statusCode: 201,
    );
    await tester.pumpWidget(MaterialApp(
      theme: AppDesign.theme(Brightness.light),
      home: Scaffold(
        body: SizedBox(
          width: 280,
          child: StatefulBuilder(
            builder: (context, setState) => HistoryPanel(
              entries: [if (!removed) e],
              onSelect: (_) {},
              onDelete: (_) => setState(() => removed = true),
              onRename: (entry, name) => setState(() => entry.name = name),
              onClear: () {},
              onNew: () {},
            ),
          ),
        ),
      ),
    ));
    await tester.longPress(find.text('app.example.com'));
    await tester.pumpAndSettle();
    expect(find.text('Remove'), findsOneWidget);
    await tester.tap(find.text('Add name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '  Send SMS ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(e.name, 'Send SMS');
    expect(find.text('Send SMS'), findsOneWidget);
    expect(find.text('app.example.com/v1/send'), findsOneWidget);

    await tester.longPress(find.text('Send SMS'));
    await tester.pumpAndSettle();
    expect(find.text('Rename'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(removed, isTrue);
    expect(find.text('Send SMS'), findsNothing);
  });

  testWidgets('named rows are pinned under Saved in name order', (tester) async {
    HistoryEntry e(String host, int minutesAgo, [String name = '']) => HistoryEntry(
          spec: RequestSpec(url: 'https://$host/'),
          time: DateTime.now().subtract(Duration(minutes: minutesAgo)),
          name: name,
        );
    final entries = [e('new.test', 1), e('z.test', 2, 'Zulu'), e('old.test', 3), e('a.test', 4, 'alpha')];
    await tester.pumpWidget(MaterialApp(
      theme: AppDesign.theme(Brightness.light),
      home: Scaffold(
        body: SizedBox(
          width: 280,
          child: HistoryPanel(
            entries: entries,
            onSelect: (_) {},
            onDelete: (_) {},
            onRename: (_, _) {},
            onClear: () {},
            onNew: () {},
          ),
        ),
      ),
    ));
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    final order = ['SAVED', 'alpha', 'Zulu', 'HISTORY', 'new.test', 'old.test'];
    for (var i = 1; i < order.length; i++) {
      expect(y(order[i - 1]), lessThan(y(order[i])), reason: '${order[i - 1]} above ${order[i]}');
    }
  });

  test('BuildInfo shortens the commit and keeps the dirty marker', () {
    BuildInfo info(String commit) => BuildInfo(version: '0.1.4', buildNumber: '', commit: commit);
    const sha = '1d9448a0123456789abcdef0123456789abcdef0';
    expect(info(sha).label, 'v0.1.4 · 1d9448a');
    expect(info('$sha-dirty').label, 'v0.1.4 · 1d9448a-dirty');
    expect(info('$sha-dirty').full, 'gcurl 0.1.4 ($sha-dirty)');
    expect(info('').label, 'v0.1.4 · local');
  });

  test('buildUri appends params and defaults scheme', () {
    final s = RequestSpec(url: 'example.com/a?x=1', params: [KV(key: 'y', value: '2 3')]);
    expect(s.buildUri().toString(), 'http://example.com/a?x=1&y=2+3');
  });
}
