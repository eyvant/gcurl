import '../models/request_spec.dart';

class CurlParseException implements Exception {
  CurlParseException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Splits a shell command line into words. Supports single quotes, double
/// quotes, `$'...'` ANSI-C strings, backslash escapes, and line
/// continuations written as `\`, `^` (cmd) or `` ` `` (PowerShell).
List<String> shellSplit(String input) {
  // Normalise line continuations first.
  final src = input
      .replaceAll(RegExp(r'\\\r?\n'), ' ')
      .replaceAll(RegExp(r'\^\r?\n'), ' ')
      .replaceAll(RegExp(r'`\r?\n'), ' ');

  final out = <String>[];
  final buf = StringBuffer();
  var inWord = false;
  var i = 0;

  while (i < src.length) {
    final c = src[i];
    if (c == ' ' || c == '\t' || c == '\n' || c == '\r') {
      if (inWord) {
        out.add(buf.toString());
        buf.clear();
        inWord = false;
      }
      i++;
      continue;
    }
    inWord = true;
    if (c == r'$' && i + 1 < src.length && src[i + 1] == "'") {
      // ANSI-C quoting: $'...'
      i += 2;
      while (i < src.length && src[i] != "'") {
        if (src[i] == r'\' && i + 1 < src.length) {
          final n = src[i + 1];
          buf.write(switch (n) {
            'n' => '\n',
            't' => '\t',
            'r' => '\r',
            _ => n,
          });
          i += 2;
        } else {
          buf.write(src[i]);
          i++;
        }
      }
      if (i >= src.length) throw CurlParseException('Unterminated \$\'...\' string');
      i++;
    } else if (c == "'") {
      final end = src.indexOf("'", i + 1);
      if (end < 0) throw CurlParseException('Unterminated single quote');
      buf.write(src.substring(i + 1, end));
      i = end + 1;
    } else if (c == '"') {
      i++;
      while (i < src.length && src[i] != '"') {
        if (src[i] == r'\' && i + 1 < src.length &&
            r'"\$`'.contains(src[i + 1])) {
          buf.write(src[i + 1]);
          i += 2;
        } else {
          buf.write(src[i]);
          i++;
        }
      }
      if (i >= src.length) throw CurlParseException('Unterminated double quote');
      i++;
    } else if (c == r'\' && i + 1 < src.length) {
      buf.write(src[i + 1]);
      i += 2;
    } else {
      buf.write(c);
      i++;
    }
  }
  if (inWord) out.add(buf.toString());
  return out;
}

// Short options that take an argument.
const _shortWithArg = {
  'X', 'H', 'd', 'u', 'A', 'e', 'b', 'm', 'F', 'o', 'w', 'x', 'c', 'E', 'r',
  'T', 'U', 'K', 'y', 'Y', 'z', 'C', 'D', 'Q', 'P',
};

// Long options that take an argument (ones we don't otherwise handle).
const _longIgnoredWithArg = {
  '--output', '--write-out', '--proxy', '--proxy-user', '--cookie-jar',
  '--retry', '--retry-delay', '--retry-max-time', '--resolve', '--cert',
  '--cacert', '--key', '--cert-type', '--key-type', '--capath', '--range',
  '--upload-file', '--config', '--dump-header', '--interface', '--limit-rate',
  '--max-filesize', '--speed-limit', '--speed-time', '--time-cond', '--trace',
  '--trace-ascii', '--unix-socket', '--connect-to', '--continue-at',
  '--expect100-timeout', '--happy-eyeballs-timeout-ms', '--keepalive-time',
  '--output-dir', '--pass', '--proto', '--proto-redir', '--quote',
  '--stderr', '--tls-max', '--ciphers', '--aws-sigv4', '--oauth2-bearer',
};

/// Parses a `curl ...` command line into a [RequestSpec].
RequestSpec parseCurl(String command) {
  final words = shellSplit(command.trim());
  if (words.isEmpty) throw CurlParseException('Empty command');
  var idx = 0;
  final first = words.first.toLowerCase();
  if (first == 'curl' || first == 'curl.exe' || first.endsWith('/curl')) {
    idx = 1;
  }

  String? method;
  String? url;
  final headers = <KV>[];
  final dataParts = <String>[];
  final formParts = <KV>[];
  var getMode = false;
  var head = false;
  var follow = false;
  var insecure = false;
  var timeout = 30;
  String? user;
  String? bearer;
  var jsonFlag = false;

  String need(String opt) {
    if (idx >= words.length) throw CurlParseException('Option $opt needs a value');
    return words[idx++];
  }

  void handle(String opt, String Function() arg) {
    switch (opt) {
      case '-X' || '--request':
        method = arg().toUpperCase();
      case '-H' || '--header':
        final h = arg();
        final c = h.indexOf(':');
        if (c > 0) {
          headers.add(KV(key: h.substring(0, c).trim(), value: h.substring(c + 1).trim()));
        }
      case '-d' || '--data' || '--data-ascii' || '--data-binary' || '--data-raw':
        // Note: `@file` references can't be resolved here; kept literally.
        dataParts.add(arg());
      case '--data-urlencode':
        final v = arg();
        final eq = v.indexOf('=');
        if (eq < 0) {
          dataParts.add(Uri.encodeQueryComponent(v));
        } else if (eq == 0) {
          dataParts.add(Uri.encodeQueryComponent(v.substring(1)));
        } else {
          dataParts.add('${v.substring(0, eq)}=${Uri.encodeQueryComponent(v.substring(eq + 1))}');
        }
      case '--json':
        dataParts.add(arg());
        jsonFlag = true;
      case '-F' || '--form' || '--form-string':
        final v = arg();
        final eq = v.indexOf('=');
        if (eq > 0) {
          formParts.add(KV(key: v.substring(0, eq), value: v.substring(eq + 1)));
        }
      case '-u' || '--user':
        user = arg();
      case '--oauth2-bearer':
        bearer = arg();
      case '-A' || '--user-agent':
        headers.add(KV(key: 'User-Agent', value: arg()));
      case '-e' || '--referer':
        headers.add(KV(key: 'Referer', value: arg()));
      case '-b' || '--cookie':
        headers.add(KV(key: 'Cookie', value: arg()));
      case '-m' || '--max-time' || '--connect-timeout':
        timeout = double.tryParse(arg())?.ceil() ?? timeout;
      case '--url':
        url = arg();
      case '-L' || '--location' || '--location-trusted':
        follow = true;
      case '-k' || '--insecure':
        insecure = true;
      case '-G' || '--get':
        getMode = true;
      case '-I' || '--head':
        head = true;
      default:
        if (_longIgnoredWithArg.contains(opt)) {
          arg();
        } else if (opt.length == 2 && _shortWithArg.contains(opt.substring(1))) {
          arg();
        }
      // Anything else (-s, -v, -i, --compressed, ...) is a flag we ignore.
    }
  }

  while (idx < words.length) {
    final w = words[idx++];
    if (w.startsWith('--') && w.length > 2) {
      handle(w, () => need(w));
    } else if (w.startsWith('-') && w.length > 1) {
      // Short options, possibly combined (-sSL) or with attached value (-XPOST).
      var j = 1;
      while (j < w.length) {
        final ch = w[j];
        final opt = '-$ch';
        if (_shortWithArg.contains(ch)) {
          final rest = w.substring(j + 1);
          handle(opt, () => rest.isNotEmpty ? rest : need(opt));
          break;
        }
        handle(opt, () => need(opt));
        j++;
      }
    } else {
      url ??= w;
    }
  }

  if (url == null) throw CurlParseException('No URL found in command');

  final spec = RequestSpec(
    url: url!,
    headers: headers,
    followRedirects: follow,
    insecure: insecure,
    timeoutSec: timeout,
  );

  // Split query string into editable params.
  final q = spec.url.indexOf('?');
  if (q >= 0) {
    final hash = spec.url.indexOf('#', q);
    final query = spec.url.substring(q + 1, hash >= 0 ? hash : null);
    spec.params = _splitPairs(query);
    spec.url = spec.url.substring(0, q) + (hash >= 0 ? spec.url.substring(hash) : '');
  }

  if (user != null) {
    final c = user!.indexOf(':');
    spec.authType = AuthType.basic;
    spec.username = c >= 0 ? user!.substring(0, c) : user!;
    spec.password = c >= 0 ? user!.substring(c + 1) : '';
  } else if (bearer != null) {
    spec.authType = AuthType.bearer;
    spec.token = bearer!;
  }

  final data = dataParts.join('&');
  if (getMode && dataParts.isNotEmpty) {
    spec.params.addAll(_splitPairs(data));
    spec.method = method ?? (head ? 'HEAD' : 'GET');
  } else if (formParts.isNotEmpty) {
    spec.bodyType = BodyType.form;
    spec.form = formParts;
    spec.method = method ?? 'POST';
  } else if (dataParts.isNotEmpty) {
    spec.method = method ?? 'POST';
    final ct = headers
        .where((h) => h.key.toLowerCase() == 'content-type')
        .map((h) => h.value.toLowerCase())
        .firstOrNull;
    if (jsonFlag) {
      spec.bodyType = BodyType.json;
      spec.body = data;
      if (!spec.hasHeader('accept')) {
        spec.headers.add(KV(key: 'Accept', value: 'application/json'));
      }
    } else if (ct != null && ct.contains('json')) {
      spec.bodyType = BodyType.json;
      spec.body = data;
    } else if (ct != null && ct.contains('xml')) {
      spec.bodyType = BodyType.xml;
      spec.body = data;
    } else if ((ct == null || ct.contains('x-www-form-urlencoded')) &&
        _looksLikeForm(data)) {
      spec.bodyType = BodyType.form;
      spec.form = _splitPairs(data);
      spec.headers.removeWhere((h) => h.key.toLowerCase() == 'content-type');
    } else {
      spec.bodyType = BodyType.text;
      spec.body = data;
      if (ct == null) {
        spec.headers.add(KV(
            key: 'Content-Type', value: 'application/x-www-form-urlencoded'));
      }
    }
  } else {
    spec.method = method ?? (head ? 'HEAD' : 'GET');
  }
  return spec;
}

bool _looksLikeForm(String s) =>
    s.isNotEmpty &&
    !s.trimLeft().startsWith('{') &&
    !s.trimLeft().startsWith('[') &&
    s.split('&').every((p) => RegExp(r'^[^=\s]+=[^\s]*$').hasMatch(p));

List<KV> _splitPairs(String s) => s
    .split('&')
    .where((p) => p.isNotEmpty)
    .map((p) {
      final eq = p.indexOf('=');
      String dec(String x) {
        try {
          return Uri.decodeQueryComponent(x);
        } catch (_) {
          return x;
        }
      }

      return eq < 0
          ? KV(key: dec(p))
          : KV(key: dec(p.substring(0, eq)), value: dec(p.substring(eq + 1)));
    })
    .toList();

enum ShellStyle { posix, cmd, powershell }

extension ShellStyleX on ShellStyle {
  String get label => switch (this) {
        ShellStyle.posix => 'Bash / zsh',
        ShellStyle.cmd => 'Windows CMD',
        ShellStyle.powershell => 'PowerShell',
      };
}

String _quote(String s, ShellStyle style) {
  switch (style) {
    case ShellStyle.posix:
      if (RegExp(r'^[A-Za-z0-9_\-./:=@,+]+$').hasMatch(s)) return s;
      return "'${s.replaceAll("'", r"'\''")}'";
    case ShellStyle.cmd:
      return '"${s.replaceAll('"', r'\"').replaceAll('%', '%%')}"';
    case ShellStyle.powershell:
      return "'${s.replaceAll("'", "''")}'";
  }
}

/// Renders a [RequestSpec] as an equivalent curl command.
String toCurl(RequestSpec spec, {ShellStyle style = ShellStyle.posix}) {
  String q(String s) => _quote(s, style);
  final exe = style == ShellStyle.powershell ? 'curl.exe' : 'curl';
  final parts = <String>[];
  String uri;
  try {
    uri = spec.buildUri().toString();
  } catch (_) {
    uri = spec.url;
  }
  final body = spec.bodyString();

  if (spec.method == 'HEAD') {
    parts.add('-I');
  } else if (!(spec.method == 'GET' && body == null) &&
      !(spec.method == 'POST' && body != null)) {
    parts.add('-X ${spec.method}');
  }
  parts.add(q(uri));
  if (spec.followRedirects) parts.add('-L');
  if (spec.insecure) parts.add('-k');

  for (final h in spec.headers.where((h) => h.isActive)) {
    parts.add('-H ${q('${h.key.trim()}: ${h.value}')}');
  }
  if (!spec.hasHeader('authorization')) {
    if (spec.authType == AuthType.basic && spec.username.isNotEmpty) {
      parts.add('-u ${q('${spec.username}:${spec.password}')}');
    } else if (spec.authType == AuthType.bearer && spec.token.isNotEmpty) {
      parts.add('-H ${q('Authorization: Bearer ${spec.token}')}');
    }
  }
  if (body != null) {
    final ct = spec.bodyType.defaultContentType;
    if (ct != null && !spec.hasHeader('content-type') && spec.bodyType != BodyType.form) {
      parts.add('-H ${q('Content-Type: $ct')}');
    }
    parts.add('--data-raw ${q(body)}');
  }
  if (spec.timeoutSec != 30) parts.add('-m ${spec.timeoutSec}');

  final sep = switch (style) {
    ShellStyle.posix => ' \\\n  ',
    ShellStyle.cmd => ' ^\n  ',
    ShellStyle.powershell => ' `\n  ',
  };
  return '$exe ${parts.join(sep)}';
}
