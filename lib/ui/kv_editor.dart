import 'package:flutter/material.dart';

import '../models/request_spec.dart';
import 'design.dart';

/// Editable table of key/value rows with enable checkboxes. Always keeps one
/// trailing empty row so the user can just start typing.
///
/// The [items] list is mutated in place; [onChanged] is called after edits.
/// Give this widget a new [Key] when [items] is replaced from outside.
class KvEditor extends StatefulWidget {
  const KvEditor({
    super.key,
    required this.items,
    required this.onChanged,
    this.keyHint = 'Key',
    this.valueHint = 'Value',
    this.keySuggestions = const [],
  });

  final List<KV> items;
  final VoidCallback onChanged;
  final String keyHint;
  final String valueHint;
  final List<String> keySuggestions;

  @override
  State<KvEditor> createState() => _KvEditorState();
}

class _Row {
  _Row(this.kv)
      : key = TextEditingController(text: kv.key),
        value = TextEditingController(text: kv.value);
  final KV kv;
  final TextEditingController key;
  final TextEditingController value;
  final FocusNode focus = FocusNode();
  void dispose() {
    key.dispose();
    value.dispose();
    focus.dispose();
  }
}

class _KvEditorState extends State<KvEditor> {
  final _rows = <_Row>[];

  @override
  void initState() {
    super.initState();
    for (final kv in widget.items) {
      _rows.add(_Row(kv));
    }
    _ensureTrailing();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _ensureTrailing() {
    if (_rows.isEmpty || _rows.last.kv.key.isNotEmpty || _rows.last.kv.value.isNotEmpty) {
      final kv = KV();
      widget.items.add(kv);
      _rows.add(_Row(kv));
    }
  }

  void _changed() {
    setState(_ensureTrailing);
    widget.onChanged();
  }

  void _remove(_Row r) {
    setState(() {
      widget.items.remove(r.kv);
      _rows.remove(r);
      r.dispose();
      _ensureTrailing();
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final mono = AppDesign.mono(context);
    final p = AppPalette.of(context);
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      itemCount: _rows.length + 1,
      separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const SizedBox(height: 6),
      itemBuilder: (context, i) {
        if (i == 0) {
          // Column header.
          return Padding(
            padding: const EdgeInsets.fromLTRB(48, 0, 48, 6),
            child: Row(children: [
              Expanded(flex: 2, child: AppFieldLabel(widget.keyHint)),
              const SizedBox(width: 8),
              Expanded(flex: 3, child: AppFieldLabel(widget.valueHint)),
            ]),
          );
        }
        final r = _rows[i - 1];
        final isTrailing = i == _rows.length;
        final faded = !isTrailing && !r.kv.enabled;
        return Opacity(
          opacity: faded ? 0.5 : 1,
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: isTrailing
                    ? Icon(AppIcons.add, size: 16, color: p.tertiaryLabel)
                    : Checkbox(
                        value: r.kv.enabled,
                        onChanged: (v) {
                          r.kv.enabled = v ?? true;
                          _changed();
                        },
                      ),
              ),
              Expanded(flex: 2, child: _keyField(r, mono)),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: TextField(
                  controller: r.value,
                  style: mono,
                  decoration: InputDecoration(hintText: isTrailing ? widget.valueHint : null),
                  onChanged: (v) {
                    r.kv.value = v;
                    _changed();
                  },
                ),
              ),
              SizedBox(
                width: 40,
                child: isTrailing
                    ? null
                    : IconButton(
                        tooltip: 'Remove',
                        icon: const Icon(AppIcons.close, size: 15),
                        onPressed: () => _remove(r),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _keyField(_Row r, TextStyle mono) {
    final isTrailing = identical(r, _rows.last);
    InputDecoration deco() => InputDecoration(hintText: isTrailing ? widget.keyHint : null);
    if (widget.keySuggestions.isEmpty) {
      return TextField(
        controller: r.key,
        style: mono,
        decoration: deco(),
        onChanged: (v) {
          r.kv.key = v;
          _changed();
        },
      );
    }
    return RawAutocomplete<String>(
      textEditingController: r.key,
      focusNode: r.focus,
      optionsBuilder: (v) {
        final q = v.text.toLowerCase();
        if (q.isEmpty) return const Iterable<String>.empty();
        return widget.keySuggestions
            .where((s) => s.toLowerCase().startsWith(q) && s.toLowerCase() != q);
      },
      onSelected: (s) {
        r.kv.key = s;
        _changed();
      },
      fieldViewBuilder: (context, controller, focusNode, onSubmit) => TextField(
        controller: controller,
        focusNode: focusNode,
        style: mono,
        decoration: deco(),
        onChanged: (v) {
          r.kv.key = v;
          _changed();
        },
      ),
      optionsViewBuilder: (context, onSelected, options) {
        final p = AppPalette.of(context);
        return Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Material(
              color: p.raised,
              elevation: 8,
              shadowColor: const Color(0x330f172a),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260, maxWidth: 300),
                child: ListView(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  shrinkWrap: true,
                  children: [
                    for (final o in options)
                      InkWell(
                        onTap: () => onSelected(o),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Text(o, style: AppDesign.mono(context)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

const commonHeaders = [
  'Accept',
  'Accept-Encoding',
  'Accept-Language',
  'Authorization',
  'Cache-Control',
  'Connection',
  'Content-Type',
  'Cookie',
  'If-Match',
  'If-Modified-Since',
  'If-None-Match',
  'Origin',
  'Pragma',
  'Range',
  'Referer',
  'User-Agent',
  'X-Api-Key',
  'X-Forwarded-For',
  'X-Request-Id',
  'X-Requested-With',
];
