import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gcurl/core/curl_command.dart';
import 'package:gcurl/models/request_spec.dart';
import 'package:gcurl/ui/design.dart';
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

  test('buildUri appends params and defaults scheme', () {
    final s = RequestSpec(url: 'example.com/a?x=1', params: [KV(key: 'y', value: '2 3')]);
    expect(s.buildUri().toString(), 'http://example.com/a?x=1&y=2+3');
  });
}
