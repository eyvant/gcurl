import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../models/request_spec.dart';
import 'transport.dart';

Transport createTransport() => IoTransport();

class IoTransport implements Transport {
  HttpClient? _client;
  bool _cancelled = false;

  @override
  bool get supportsLowLevelOptions => true;

  @override
  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  @override
  Future<ResponseResult> send(RequestSpec spec) async {
    final log = <String>[];
    final sw = Stopwatch()..start();
    _cancelled = false;
    final timeout = Duration(seconds: spec.timeoutSec <= 0 ? 3600 : spec.timeoutSec);

    final client = HttpClient()
      ..connectionTimeout = timeout
      ..autoUncompress = true
      ..userAgent = userAgent;
    if (spec.insecure) {
      client.badCertificateCallback = (cert, host, port) {
        log.add('* WARNING: accepting untrusted certificate for $host:$port');
        log.add('*   subject: ${cert.subject}');
        log.add('*   issuer:  ${cert.issuer}');
        return true;
      };
    }
    _client = client;

    try {
      final uri = spec.buildUri();
      final future = _run(client, spec, uri, log, sw);
      return await future.timeout(timeout, onTimeout: () {
        client.close(force: true);
        throw TimeoutException('Operation timed out after ${timeout.inSeconds}s');
      });
    } catch (e) {
      sw.stop();
      final msg = _cancelled ? 'Request cancelled' : _describe(e);
      log.add('* $msg');
      return ResponseResult.failure(msg, sw.elapsed, log);
    } finally {
      client.close(force: true);
      _client = null;
    }
  }

  Future<ResponseResult> _run(
    HttpClient client,
    RequestSpec spec,
    Uri uri,
    List<String> log,
    Stopwatch sw,
  ) async {
    log.add('* Connecting to ${uri.host} port ${uri.port} (${uri.scheme})');
    final req = await client.openUrl(spec.method, uri);
    final tConnect = sw.elapsedMilliseconds;
    log.add('* Connected in $tConnect ms');

    req.followRedirects = spec.followRedirects;
    req.maxRedirects = spec.maxRedirects;
    req.persistentConnection = false;

    for (final h in spec.effectiveHeaders()) {
      req.headers.set(h.key, h.value, preserveHeaderCase: true);
    }
    final body = spec.bodyBytes();
    if (body != null) {
      req.contentLength = body.length;
    } else if (spec.method != 'GET' && spec.method != 'HEAD') {
      req.contentLength = 0;
    }

    final target = uri.hasQuery ? '${uri.path.isEmpty ? '/' : uri.path}?${uri.query}' : (uri.path.isEmpty ? '/' : uri.path);
    log.add('> ${spec.method} $target HTTP/1.1');
    log.add('> Host: ${uri.hasPort && !_defaultPort(uri) ? '${uri.host}:${uri.port}' : uri.host}');
    req.headers.forEach((name, values) {
      if (name.toLowerCase() == 'host') return;
      for (final v in values) {
        log.add('> $name: $v');
      }
    });
    log.add('>');
    if (body != null && body.isNotEmpty) {
      req.add(body);
      log.add('* upload completely sent off: ${body.length} bytes');
    }

    final resp = await req.close();
    final tFirstByte = sw.elapsedMilliseconds;

    for (final r in resp.redirects) {
      log.add('* Redirect ${r.statusCode} -> ${r.location} (${r.method})');
    }

    final headers = <MapEntry<String, String>>[];
    log.add('< HTTP/1.1 ${resp.statusCode} ${resp.reasonPhrase}');
    resp.headers.forEach((name, values) {
      for (final v in values) {
        headers.add(MapEntry(name, v));
        log.add('< $name: $v');
      }
    });
    log.add('<');

    final builder = BytesBuilder(copy: false);
    await for (final chunk in resp) {
      if (_cancelled) throw CancelledException();
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();
    sw.stop();

    final finalUri = resp.redirects.isNotEmpty ? uri.resolveUri(resp.redirects.last.location) : uri;
    log.add('* Received ${bytes.length} bytes (decoded)');
    log.add('* Timing: connect ${tConnect}ms, first byte ${tFirstByte}ms, total ${sw.elapsedMilliseconds}ms');
    log.add('* Connection closed');

    return ResponseResult(
      statusCode: resp.statusCode,
      reasonPhrase: resp.reasonPhrase,
      headers: headers,
      bodyBytes: Uint8List.fromList(bytes),
      elapsed: sw.elapsed,
      finalUrl: finalUri.toString(),
      log: log,
    );
  }

  bool _defaultPort(Uri u) =>
      (u.scheme == 'http' && u.port == 80) || (u.scheme == 'https' && u.port == 443);

  String _describe(Object e) {
    if (e is SocketException) {
      return 'Could not connect: ${e.message}${e.osError != null ? ' (${e.osError!.message})' : ''}';
    }
    if (e is HandshakeException) return 'TLS handshake failed: ${e.message}${e.osError != null ? ' (${e.osError!.message})' : ''}';
    if (e is RedirectException) return 'Redirect error: ${e.message}';
    if (e is TimeoutException) return e.message ?? 'Timed out';
    if (e is FormatException) return 'Invalid URL or data: ${e.message}';
    if (e is ArgumentError) return 'Invalid argument: ${e.message}';
    if (e is HttpException) return 'HTTP error: ${e.message}';
    return e.toString();
  }
}
