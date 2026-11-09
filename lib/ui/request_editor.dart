import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/curl_command.dart';
import '../models/request_spec.dart';
import 'design.dart';
import 'kv_editor.dart';

/// Below this card width the tabs tighten and chip-row actions go icon-only.
const _compactWidth = 440.0;

/// Card with tabs for everything except method + URL.
/// Rebuild with a new [Key] whenever [spec] is replaced.
class RequestEditor extends StatefulWidget {
  const RequestEditor({
    super.key,
    required this.spec,
    required this.onChanged,
    required this.lowLevelOptions,
  });

  final RequestSpec spec;
  final VoidCallback onChanged;
  final bool lowLevelOptions;

  @override
  State<RequestEditor> createState() => _RequestEditorState();
}

class _RequestEditorState extends State<RequestEditor> {
  late final _body = TextEditingController(text: widget.spec.body);
  late final _user = TextEditingController(text: widget.spec.username);
  late final _pass = TextEditingController(text: widget.spec.password);
  late final _token = TextEditingController(text: widget.spec.token);
  late final _timeout = TextEditingController(text: '${widget.spec.timeoutSec}');
  late final _maxRedirects = TextEditingController(text: '${widget.spec.maxRedirects}');
  bool _showPass = false;
  ShellStyle _shell = ShellStyle.posix;

  RequestSpec get spec => widget.spec;

  @override
  void dispose() {
    for (final c in [_body, _user, _pass, _token, _timeout, _maxRedirects]) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    setState(() {});
    widget.onChanged();
  }

  int _count(List<KV> l) => l.where((e) => e.isActive).length;

  Tab _tab(String label, {int? count, bool dot = false}) {
    final p = AppPalette.of(context);
    return Tab(
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label),
        if (count != null && count > 0) ...[
          const SizedBox(width: 6),
          Text('$count', style: TextStyle(color: p.accent, fontWeight: FontWeight.w700)),
        ],
        if (dot) ...[
          const SizedBox(width: 6),
          Container(
              width: 6, height: 6, decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle)),
        ],
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: LayoutBuilder(builder: (context, c) {
        final compact = c.maxWidth < _compactWidth;
        return DefaultTabController(
          length: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 4),
                child: AppEdgeFade(
                  child: TabBar(
                    isScrollable: true,
                    labelPadding: compact ? const EdgeInsets.symmetric(horizontal: 6) : null,
                    tabs: [
                      _tab('Params', count: _count(spec.params)),
                      _tab('Headers', count: _count(spec.headers)),
                      _tab('Body', dot: spec.bodyType != BodyType.none),
                      _tab('Auth', dot: spec.authType != AuthType.none),
                      _tab('Options'),
                      _tab('cURL'),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    KvEditor(
                      items: spec.params,
                      onChanged: _changed,
                      keyHint: 'Parameter',
                    ),
                    KvEditor(
                      items: spec.headers,
                      onChanged: _changed,
                      keyHint: 'Header',
                      keySuggestions: commonHeaders,
                    ),
                    _bodyTab(context, compact),
                    _authTab(context),
                    _optionsTab(context),
                    _curlTab(context, compact),
                  ],
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  /// Choice chips on one line, scrolling sideways when they don't fit
  /// (instead of wrapping onto a second row on phones).
  Widget _chipRow(List<Widget> chips) => AppEdgeFade(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (var i = 0; i < chips.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              chips[i],
            ],
          ]),
        ),
      );

  /// Action at the end of a chip row: labelled when the card has room,
  /// icon-only (with tooltip) when it doesn't.
  Widget _trailingAction(IconData icon, String label, VoidCallback onPressed,
      {required bool compact}) {
    if (compact) {
      return IconButton(
        tooltip: label,
        constraints: const BoxConstraints(minWidth: 34, minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        icon: Icon(icon, size: 18, color: AppPalette.of(context).accent),
        onPressed: onPressed,
      );
    }
    return TextButton.icon(icon: Icon(icon, size: 16), label: Text(label), onPressed: onPressed);
  }

  Widget _bodyTab(BuildContext context, bool compact) {
    final p = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: _chipRow([
                  for (final t in BodyType.values)
                    ChoiceChip(
                      label: Text(compact && t == BodyType.form ? 'Form' : t.label),
                      selected: spec.bodyType == t,
                      onSelected: (_) {
                        spec.bodyType = t;
                        _changed();
                      },
                    ),
                ]),
              ),
              if (spec.bodyType == BodyType.json)
                _trailingAction(AppIcons.wand, 'Format', _formatJson, compact: compact),
            ],
          ),
        ),
        Expanded(
          child: switch (spec.bodyType) {
            BodyType.none => AppStatusView(
                icon: AppIcons.empty,
                title: 'No body',
                message: 'Pick JSON, Text, XML or Form above to send a request body.',
                color: p.secondaryLabel,
              ),
            BodyType.form => KvEditor(
                items: spec.form,
                onChanged: _changed,
                keyHint: 'Field',
              ),
            _ => Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: TextField(
                  controller: _body,
                  style: AppDesign.mono(context),
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(
                    fillColor: p.code,
                    hintText: spec.bodyType == BodyType.json
                        ? '{\n  "key": "value"\n}'
                        : 'Request body',
                  ),
                  onChanged: (v) {
                    spec.body = v;
                    widget.onChanged();
                  },
                ),
              ),
          },
        ),
      ],
    );
  }

  void _formatJson() {
    try {
      final pretty = const JsonEncoder.withIndent('  ').convert(jsonDecode(_body.text));
      _body.text = pretty;
      spec.body = pretty;
      _changed();
    } catch (e) {
      showAppToast(context, 'Invalid JSON: ${e is FormatException ? e.message : e}',
          tone: ToastTone.error);
    }
  }

  Widget _authTab(BuildContext context) {
    final p = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: CupertinoSlidingSegmentedControl<AuthType>(
            groupValue: spec.authType,
            backgroundColor: p.label.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.07 : 0.05),
            thumbColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xff2c3544) : Colors.white,
            padding: const EdgeInsets.all(3),
            children: {
              for (final (t, l) in [
                (AuthType.none, 'None'),
                (AuthType.basic, 'Basic'),
                (AuthType.bearer, 'Bearer token'),
              ])
                t: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Text(l,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(color: p.label)),
                ),
            },
            onValueChanged: (v) {
              spec.authType = v ?? AuthType.none;
              _changed();
            },
          ),
        ),
        const SizedBox(height: 20),
        if (spec.authType == AuthType.none)
          Text('No authentication will be added.', style: Theme.of(context).textTheme.bodySmall),
        if (spec.authType == AuthType.basic) ...[
          AppLabeledField(
            label: 'Username',
            child: TextField(
              controller: _user,
              onChanged: (v) {
                spec.username = v;
                widget.onChanged();
              },
            ),
          ),
          const SizedBox(height: 16),
          AppLabeledField(
            label: 'Password',
            child: TextField(
              controller: _pass,
              obscureText: !_showPass,
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  tooltip: _showPass ? 'Hide' : 'Show',
                  icon: Icon(_showPass ? AppIcons.hidden : AppIcons.visible, size: 18),
                  onPressed: () => setState(() => _showPass = !_showPass),
                ),
              ),
              onChanged: (v) {
                spec.password = v;
                widget.onChanged();
              },
            ),
          ),
        ],
        if (spec.authType == AuthType.bearer)
          AppLabeledField(
            label: 'Token',
            child: TextField(
              controller: _token,
              style: AppDesign.mono(context),
              onChanged: (v) {
                spec.token = v;
                widget.onChanged();
              },
            ),
          ),
        if (spec.authType != AuthType.none && spec.hasHeader('authorization'))
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: _notice(context, AppIcons.warning, p.warning,
                'An Authorization header is set manually and takes precedence.'),
          ),
        if (spec.authType != AuthType.none)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: _notice(context, AppIcons.lock, p.secondaryLabel,
                'Credentials are stored in local history. Clear history to remove them.'),
          ),
      ],
    );
  }

  Widget _notice(BuildContext context, IconData icon, Color color, String text) {
    final p = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: p.tint(color),
        borderRadius: BorderRadius.circular(AppDesign.radiusControl),
      ),
      child: Row(children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: p.label))),
      ]),
    );
  }

  Widget _optionsTab(BuildContext context) {
    final enabled = widget.lowLevelOptions;
    final p = AppPalette.of(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        if (!enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: _notice(context, AppIcons.info, p.accent,
                'In a browser, redirects and TLS checks are controlled by the browser.'),
          ),
        AppSwitchRow(
          title: 'Follow redirects',
          subtitle: 'Like curl -L',
          value: spec.followRedirects,
          onChanged: enabled
              ? (v) {
                  spec.followRedirects = v;
                  _changed();
                }
              : null,
        ),
        const Divider(indent: 16, endIndent: 16),
        AppSwitchRow(
          title: 'Skip TLS verification',
          subtitle: 'Like curl -k — accepts self-signed or invalid certificates',
          value: spec.insecure,
          onChanged: enabled
              ? (v) {
                  spec.insecure = v;
                  _changed();
                }
              : null,
        ),
        const Divider(indent: 16, endIndent: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: AppLabeledField(
                  label: 'Timeout (seconds)',
                  child: TextField(
                    controller: _timeout,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) {
                      spec.timeoutSec = int.tryParse(v) ?? 30;
                      widget.onChanged();
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppLabeledField(
                  label: 'Max redirects',
                  child: TextField(
                    controller: _maxRedirects,
                    enabled: enabled && spec.followRedirects,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (v) {
                      spec.maxRedirects = int.tryParse(v) ?? 10;
                      widget.onChanged();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _curlTab(BuildContext context, bool compact) {
    final p = AppPalette.of(context);
    final cmd = toCurl(spec, style: _shell);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: _chipRow([
                  for (final s in ShellStyle.values)
                    ChoiceChip(
                      label: Text(s.label),
                      selected: _shell == s,
                      onSelected: (_) => setState(() => _shell = s),
                    ),
                ]),
              ),
              _trailingAction(AppIcons.copy, 'Copy', () {
                Clipboard.setData(ClipboardData(text: cmd));
                showAppToast(context, 'curl command copied');
              }, compact: compact),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            decoration: BoxDecoration(
              color: p.code,
              border: Border.all(color: p.border),
              borderRadius: BorderRadius.circular(AppDesign.radiusControl),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: SelectableText(cmd, style: AppDesign.mono(context)),
            ),
          ),
        ),
      ],
    );
  }
}
