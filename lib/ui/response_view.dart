import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/request_spec.dart';
import 'design.dart';

const _maxDisplayChars = 400000;

class ResponseView extends StatefulWidget {
  const ResponseView({super.key, required this.result, required this.loading});

  final ResponseResult? result;
  final bool loading;

  @override
  State<ResponseView> createState() => _ResponseViewState();
}

class _ResponseViewState extends State<ResponseView> {
  bool _pretty = true;
  bool _wrap = true;

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final p = AppPalette.of(context);
    Widget child;
    if (r == null) {
      child = widget.loading
          ? const Center(child: CircularProgressIndicator())
          : const AppStatusView(
              icon: AppIcons.send,
              title: 'Send a request',
              message:
                  'Enter a URL and press Send or Ctrl+Enter. Paste a curl command into the URL bar to import it.',
            );
    } else {
      child = DefaultTabController(
        length: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _statusBar(context, r),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: TabBar(
                isScrollable: true,
                tabs: [
                  const Tab(text: 'Body'),
                  Tab(
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Headers'),
                      if (r.headers.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Text('${r.headers.length}',
                            style: TextStyle(color: p.accent, fontWeight: FontWeight.w700)),
                      ],
                    ]),
                  ),
                  const Tab(text: 'Verbose'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _body(context, r),
                  _headers(context, r),
                  _codeBlock(context, r.log.join('\n'), wrap: false),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return AppCard(
      child: Stack(children: [
        Positioned.fill(child: child),
        if (widget.loading && r != null)
          const Positioned(left: 0, right: 0, top: 0, child: LinearProgressIndicator(minHeight: 2)),
      ]),
    );
  }

  Widget _statusBar(BuildContext context, ResponseResult r) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final color = p.status(r.statusCode);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 14,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppPill(
                label: r.isError ? 'Failed' : '${r.statusCode} ${r.reasonPhrase}'.trim(),
                color: color,
                icon: r.isError ? AppIcons.error : null,
              ),
              _meta(context, AppIcons.timer, _fmtMs(r.elapsed)),
              if (!r.isError) _meta(context, AppIcons.size, _fmtSize(r.bodyBytes.length)),
              if (!r.isError && r.contentType.isNotEmpty)
                Text(r.contentType.split(';').first, style: t.bodySmall),
            ],
          ),
          if (r.isError)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SelectableText(r.error!, style: t.bodyMedium?.copyWith(color: p.danger)),
            )
          else if (r.finalUrl.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                Icon(AppIcons.link, size: 14, color: p.tertiaryLabel),
                const SizedBox(width: 6),
                Expanded(
                  child: SelectableText(r.finalUrl,
                      maxLines: 1, style: AppDesign.mono(context, size: 12, color: p.secondaryLabel)),
                ),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _meta(BuildContext context, IconData icon, String text) {
    final p = AppPalette.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 15, color: p.tertiaryLabel),
      const SizedBox(width: 5),
      Text(text,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: p.label, fontWeight: FontWeight.w600)),
    ]);
  }

  Widget _body(BuildContext context, ResponseResult r) {
    if (r.isError) return _codeBlock(context, r.log.join('\n'), wrap: true);
    final p = AppPalette.of(context);
    final ct = r.contentType.toLowerCase();
    if (ct.startsWith('image/') && !ct.contains('svg') && r.bodyBytes.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Center(
          child: InteractiveViewer(
            child: Image.memory(r.bodyBytes,
                errorBuilder: (_, e, s) => Text('Could not decode image: $e')),
          ),
        ),
      );
    }

    final raw = r.bodyText;
    var shown = raw;
    var isJson = false;
    if (_pretty) {
      final trimmed = raw.trimLeft();
      if (ct.contains('json') || trimmed.startsWith('{') || trimmed.startsWith('[')) {
        try {
          shown = const JsonEncoder.withIndent('  ').convert(jsonDecode(raw));
          isJson = true;
        } catch (_) {}
      }
    }
    final truncated = shown.length > _maxDisplayChars;
    if (truncated) shown = shown.substring(0, _maxDisplayChars);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 6),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Pretty'),
                selected: _pretty,
                onSelected: (v) => setState(() => _pretty = v),
              ),
              const SizedBox(width: 6),
              FilterChip(
                label: const Text('Wrap'),
                selected: _wrap,
                onSelected: (v) => setState(() => _wrap = v),
              ),
              const SizedBox(width: 10),
              if (isJson) AppPill(label: 'JSON', color: p.indigo),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(AppIcons.copy, size: 16),
                label: const Text('Copy'),
                onPressed: () => _copy(context, raw, 'Body copied'),
              ),
            ],
          ),
        ),
        if (truncated)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Text(
              'Showing the first ${_fmtSize(_maxDisplayChars)} — Copy gets the full body.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: p.warning),
            ),
          ),
        Expanded(
          child: raw.isEmpty
              ? AppStatusView(icon: AppIcons.empty, title: 'Empty body', color: p.secondaryLabel)
              : _codeBlock(context, shown, wrap: _wrap),
        ),
      ],
    );
  }

  Widget _headers(BuildContext context, ResponseResult r) {
    final p = AppPalette.of(context);
    if (r.headers.isEmpty) {
      return AppStatusView(icon: AppIcons.empty, title: 'No headers', color: p.secondaryLabel);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 8, 2),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(AppIcons.copy, size: 16),
              label: const Text('Copy'),
              onPressed: () => _copy(context,
                  r.headers.map((h) => '${h.key}: ${h.value}').join('\n'), 'Headers copied'),
            ),
          ),
        ),
        Expanded(
          child: SelectionArea(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              itemCount: r.headers.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (_, i) {
                final h = r.headers[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 200,
                        child: Text(h.key,
                            style: AppDesign.mono(context, color: p.secondaryLabel)
                                .copyWith(fontWeight: FontWeight.w600)),
                      ),
                      Expanded(child: Text(h.value, style: AppDesign.mono(context))),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _codeBlock(BuildContext context, String text, {required bool wrap}) {
    final p = AppPalette.of(context);
    final content = SelectableText(text, style: AppDesign.mono(context));
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
        color: p.code,
        border: Border.all(color: p.border),
        borderRadius: BorderRadius.circular(AppDesign.radiusControl),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDesign.radiusControl),
        child: wrap
            ? SingleChildScrollView(padding: const EdgeInsets.all(12), child: content)
            : SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: content),
              ),
      ),
    );
  }
}

void _copy(BuildContext context, String text, String msg) {
  Clipboard.setData(ClipboardData(text: text));
  showAppToast(context, msg);
}

String _fmtMs(Duration d) {
  final ms = d.inMilliseconds;
  return ms < 1000 ? '$ms ms' : '${(ms / 1000).toStringAsFixed(2)} s';
}

String _fmtSize(int n) {
  if (n < 1024) return '$n B';
  if (n < 1024 * 1024) return '${(n / 1024).toStringAsFixed(1)} KB';
  return '${(n / 1024 / 1024).toStringAsFixed(2)} MB';
}
