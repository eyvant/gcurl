import 'dart:async';

import 'package:http/http.dart' as http;

import '../models/request_spec.dart';
import 'transport.dart';

Transport createTransport() => WebTransport();

/// Browser transport. The browser controls redirects, TLS, cookies and
/// forbidden headers (Host, User-Agent, ...), and requests are subject to CORS.
class WebTransport implements Transport {
  http.Client? _client;
  bool _cancelled = false;

  @override
  bool get supportsLowLevelOptions => false;

  @override
  void cancel() {
    _cancelled = true;
    _client?.close();
  }

  @override
  Future<ResponseResult> send(RequestSpec spec) async {
    final log = <String>[
      '* Web build: request goes through the browser (CORS applies;',
      '*   redirects, TLS verification and some headers are browser-controlled)',
    ];
    final sw = Stopwatch()..start();
    _cancelled = false;
    final client = http.Client();
    _client = client;
    try {
      final uri = spec.buildUri();
      final req = http.Request(spec.method, uri);
      log.add('> ${spec.method} $uri');
      for (final h in spec.effectiveHeaders()) {
        req.headers[h.key] = h.value;
        log.add('> ${h.key}: ${h.value}');
      }
      final body = spec.bodyBytes();
      if (body != null) req.bodyBytes = body;
      log.add('>');

      final streamed = await client
          .send(req)
          .timeout(Duration(seconds: spec.timeoutSec <= 0 ? 3600 : spec.timeoutSec));
      final resp = await http.Response.fromStream(streamed);
      sw.stop();

      final headers = <MapEntry<String, String>>[];
      log.add('< ${resp.statusCode} ${resp.reasonPhrase ?? ''}');
      resp.headers.forEach((k, v) {
        headers.add(MapEntry(k, v));
        log.add('< $k: $v');
      });
      log.add('<');
      log.add('* Received ${resp.bodyBytes.length} bytes in ${sw.elapsedMilliseconds} ms');

      return ResponseResult(
        statusCode: resp.statusCode,
        reasonPhrase: resp.reasonPhrase ?? '',
        headers: headers,
        bodyBytes: resp.bodyBytes,
        elapsed: sw.elapsed,
        finalUrl: uri.toString(),
        log: log,
      );
    } catch (e) {
      sw.stop();
      final msg = _cancelled
          ? 'Request cancelled'
          : (e is TimeoutException
              ? 'Operation timed out'
              : '$e\n(On the web this is often a CORS or network error.)');
      log.add('* $msg');
      return ResponseResult.failure(msg, sw.elapsed, log);
    } finally {
      client.close();
      _client = null;
    }
  }
}
