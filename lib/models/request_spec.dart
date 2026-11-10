import 'dart:convert';
import 'dart:typed_data';

/// A key/value row used for query params, headers and form fields.
class KV {
  KV({this.key = '', this.value = '', this.enabled = true});

  String key;
  String value;
  bool enabled;

  bool get isActive => enabled && key.trim().isNotEmpty;

  KV copy() => KV(key: key, value: value, enabled: enabled);

  Map<String, dynamic> toJson() => {'k': key, 'v': value, 'e': enabled};

  factory KV.fromJson(Map<String, dynamic> j) => KV(
        key: j['k'] as String? ?? '',
        value: j['v'] as String? ?? '',
        enabled: j['e'] as bool? ?? true,
      );
}

enum BodyType { none, json, text, xml, form }

extension BodyTypeX on BodyType {
  String get label => switch (this) {
        BodyType.none => 'None',
        BodyType.json => 'JSON',
        BodyType.text => 'Text',
        BodyType.xml => 'XML',
        BodyType.form => 'Form (urlencoded)',
      };

  String? get defaultContentType => switch (this) {
        BodyType.none => null,
        BodyType.json => 'application/json',
        BodyType.text => 'text/plain; charset=utf-8',
        BodyType.xml => 'application/xml',
        BodyType.form => 'application/x-www-form-urlencoded',
      };
}

enum AuthType { none, basic, bearer }

const httpMethods = [
  'GET',
  'POST',
  'PUT',
  'PATCH',
  'DELETE',
  'HEAD',
  'OPTIONS',
];

/// Everything needed to describe (and replay) one HTTP request.
class RequestSpec {
  RequestSpec({
    this.method = 'GET',
    this.url = '',
    List<KV>? params,
    List<KV>? headers,
    this.bodyType = BodyType.none,
    this.body = '',
    List<KV>? form,
    this.authType = AuthType.none,
    this.username = '',
    this.password = '',
    this.token = '',
    this.followRedirects = true,
    this.maxRedirects = 10,
    this.insecure = false,
    this.timeoutSec = 30,
  })  : params = params ?? [],
        headers = headers ?? [],
        form = form ?? [];

  String method;
  String url;
  List<KV> params;
  List<KV> headers;
  BodyType bodyType;
  String body;
  List<KV> form;
  AuthType authType;
  String username;
  String password;
  String token;
  bool followRedirects;
  int maxRedirects;
  bool insecure;
  int timeoutSec;

  RequestSpec copy() => RequestSpec.fromJson(toJson());

  /// URL with scheme defaulted to http:// (like curl) and enabled params appended.
  Uri buildUri() {
    var raw = url.trim();
    if (!RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(raw)) {
      raw = 'http://$raw';
    }
    final active = params.where((p) => p.isActive).toList();
    if (active.isNotEmpty) {
      final qs = active
          .map((p) =>
              '${Uri.encodeQueryComponent(p.key)}=${Uri.encodeQueryComponent(p.value)}')
          .join('&');
      final hashIdx = raw.indexOf('#');
      final fragment = hashIdx >= 0 ? raw.substring(hashIdx) : '';
      if (hashIdx >= 0) raw = raw.substring(0, hashIdx);
      raw += (raw.contains('?') ? (raw.endsWith('?') || raw.endsWith('&') ? '' : '&') : '?') + qs;
      raw += fragment;
    }
    return Uri.parse(raw);
  }

  bool hasHeader(String name) => headers
      .any((h) => h.isActive && h.key.trim().toLowerCase() == name.toLowerCase());

  /// Final ordered list of headers that will be sent (user + derived).
  List<MapEntry<String, String>> effectiveHeaders() {
    final out = <MapEntry<String, String>>[
      for (final h in headers)
        if (h.isActive) MapEntry(h.key.trim(), h.value),
    ];
    if (!hasHeader('authorization')) {
      if (authType == AuthType.basic && username.isNotEmpty) {
        final enc = base64Encode(utf8.encode('$username:$password'));
        out.add(MapEntry('Authorization', 'Basic $enc'));
      } else if (authType == AuthType.bearer && token.isNotEmpty) {
        out.add(MapEntry('Authorization', 'Bearer $token'));
      }
    }
    final body = bodyBytes();
    if (body != null && !hasHeader('content-type')) {
      final ct = bodyType.defaultContentType;
      if (ct != null) out.add(MapEntry('Content-Type', ct));
    }
    return out;
  }

  String? bodyString() {
    switch (bodyType) {
      case BodyType.none:
        return null;
      case BodyType.form:
        return form
            .where((f) => f.isActive)
            .map((f) =>
                '${Uri.encodeQueryComponent(f.key)}=${Uri.encodeQueryComponent(f.value)}')
            .join('&');
      default:
        return body;
    }
  }

  Uint8List? bodyBytes() {
    final s = bodyString();
    if (s == null) return null;
    return Uint8List.fromList(utf8.encode(s));
  }

  Map<String, dynamic> toJson() => {
        'method': method,
        'url': url,
        'params': params.map((e) => e.toJson()).toList(),
        'headers': headers.map((e) => e.toJson()).toList(),
        'bodyType': bodyType.name,
        'body': body,
        'form': form.map((e) => e.toJson()).toList(),
        'authType': authType.name,
        'username': username,
        'password': password,
        'token': token,
        'followRedirects': followRedirects,
        'maxRedirects': maxRedirects,
        'insecure': insecure,
        'timeoutSec': timeoutSec,
      };

  factory RequestSpec.fromJson(Map<String, dynamic> j) {
    List<KV> kvs(String k) => ((j[k] as List?) ?? [])
        .map((e) => KV.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return RequestSpec(
      method: j['method'] as String? ?? 'GET',
      url: j['url'] as String? ?? '',
      params: kvs('params'),
      headers: kvs('headers'),
      bodyType: BodyType.values.asNameMap()[j['bodyType']] ?? BodyType.none,
      body: j['body'] as String? ?? '',
      form: kvs('form'),
      authType: AuthType.values.asNameMap()[j['authType']] ?? AuthType.none,
      username: j['username'] as String? ?? '',
      password: j['password'] as String? ?? '',
      token: j['token'] as String? ?? '',
      followRedirects: j['followRedirects'] as bool? ?? true,
      maxRedirects: j['maxRedirects'] as int? ?? 10,
      insecure: j['insecure'] as bool? ?? false,
      timeoutSec: j['timeoutSec'] as int? ?? 30,
    );
  }
}

/// The outcome of sending a request.
class ResponseResult {
  ResponseResult({
    required this.statusCode,
    required this.reasonPhrase,
    required this.headers,
    required this.bodyBytes,
    required this.elapsed,
    required this.finalUrl,
    required this.log,
    this.error,
  });

  factory ResponseResult.failure(String error, Duration elapsed, List<String> log) =>
      ResponseResult(
        statusCode: 0,
        reasonPhrase: '',
        headers: const [],
        bodyBytes: Uint8List(0),
        elapsed: elapsed,
        finalUrl: '',
        log: log,
        error: error,
      );

  final int statusCode;
  final String reasonPhrase;
  final List<MapEntry<String, String>> headers;
  final Uint8List bodyBytes;
  final Duration elapsed;
  final String finalUrl;
  final List<String> log;
  final String? error;

  bool get isError => error != null;

  String? header(String name) {
    for (final h in headers) {
      if (h.key.toLowerCase() == name.toLowerCase()) return h.value;
    }
    return null;
  }

  String get contentType => header('content-type') ?? '';

  String get bodyText => utf8.decode(bodyBytes, allowMalformed: true);
}

/// A saved entry in the request history.
class HistoryEntry {
  HistoryEntry({
    required this.spec,
    required this.time,
    this.statusCode,
    this.elapsedMs,
    this.name = '',
  });

  final RequestSpec spec;
  final DateTime time;
  final int? statusCode;
  final int? elapsedMs;

  /// Optional user-given label; empty when unnamed.
  String name;

  bool get isNamed => name.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'spec': spec.toJson(),
        'time': time.toIso8601String(),
        'status': statusCode,
        'ms': elapsedMs,
        if (isNamed) 'name': name,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        spec: RequestSpec.fromJson(Map<String, dynamic>.from(j['spec'] as Map)),
        time: DateTime.tryParse(j['time'] as String? ?? '') ?? DateTime.now(),
        statusCode: j['status'] as int?,
        elapsedMs: j['ms'] as int?,
        name: j['name'] as String? ?? '',
      );
}
