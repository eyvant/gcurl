import 'package:flutter/cupertino.dart' show CupertinoSlidingSegmentedControl;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/curl_command.dart';
import '../core/history_store.dart';
import '../core/transport.dart';
import '../desktop/window_chrome.dart';
import '../models/request_spec.dart';
import 'design.dart';
import 'history_panel.dart';
import 'request_editor.dart';
import 'response_view.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.isDark, required this.onToggleTheme});

  final bool isDark;
  final VoidCallback onToggleTheme;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _transport = Transport();
  final _store = HistoryStore();
  final _url = TextEditingController();
  final _urlFocus = FocusNode();
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  RequestSpec _spec = RequestSpec();
  int _generation = 0; // bump to rebuild editors after replacing _spec
  ResponseResult? _result;
  bool _loading = false;
  bool _sidebar = true;
  List<HistoryEntry> _history = [];

  /// Phone layout (set in build): one pane at a time.
  bool _compact = false;

  /// Visible pane in the phone layout: 0 = request, 1 = response.
  int _pane = 0;

  @override
  void initState() {
    super.initState();
    _store.load().then((h) {
      if (mounted) setState(() => _history = h);
    });
  }

  @override
  void dispose() {
    _url.dispose();
    _urlFocus.dispose();
    super.dispose();
  }

  void _loadSpec(RequestSpec spec) {
    setState(() {
      _spec = spec;
      _url.text = spec.url;
      _generation++;
      _pane = 0; // phones: show the request that was just loaded
    });
  }

  Future<void> _send() async {
    if (_loading) return;
    if (_spec.url.trim().isEmpty) {
      showAppToast(context, 'Enter a URL first', tone: ToastTone.info);
      _urlFocus.requestFocus();
      return;
    }
    try {
      _spec.buildUri();
    } catch (e) {
      showAppToast(context, 'Invalid URL', tone: ToastTone.error);
      return;
    }
    setState(() {
      _loading = true;
      // Phones: show the response pane right away (spinner, then result).
      if (_compact) _pane = 1;
    });
    if (_compact) FocusManager.instance.primaryFocus?.unfocus();
    final snapshot = _spec.copy()
      ..params.removeWhere((e) => e.key.isEmpty && e.value.isEmpty)
      ..headers.removeWhere((e) => e.key.isEmpty && e.value.isEmpty)
      ..form.removeWhere((e) => e.key.isEmpty && e.value.isEmpty);
    final result = await _transport.send(snapshot);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _result = result;
      _history.insert(
        0,
        HistoryEntry(
          spec: snapshot,
          time: DateTime.now(),
          statusCode: result.statusCode,
          elapsedMs: result.elapsed.inMilliseconds,
        ),
      );
      _history = HistoryStore.trim(_history);
    });
    _store.save(_history);
  }

  void _cancel() => _transport.cancel();

  bool _tryImport(String text) {
    try {
      _loadSpec(parseCurl(text));
      showAppToast(context, 'curl command imported');
      return true;
    } catch (e) {
      showAppToast(context, 'Could not parse: $e', tone: ToastTone.error);
      return false;
    }
  }

  Future<void> _importDialog() async {
    final ctrl = TextEditingController();
    final clip = await Clipboard.getData(Clipboard.kTextPlain);
    if (clip?.text?.trimLeft().toLowerCase().startsWith('curl') ?? false) {
      ctrl.text = clip!.text!;
    }
    if (!mounted) return;
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Import curl command'),
        content: SizedBox(
          width: 620,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Paste a command copied from a terminal, browser DevTools or API docs.'),
              const SizedBox(height: 14),
              TextField(
                controller: ctrl,
                autofocus: true,
                maxLines: 12,
                minLines: 8,
                style: AppDesign.mono(c),
                decoration: const InputDecoration(
                  hintText: "curl -X POST 'https://api.example.com/items' \\\n"
                      "  -H 'Content-Type: application/json' \\\n"
                      "  -d '{\"name\": \"gcurl\"}'",
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Import')),
        ],
      ),
    );
    ctrl.dispose();
    if (text != null && text.trim().isNotEmpty) _tryImport(text);
  }

  void _copyCurl() {
    Clipboard.setData(ClipboardData(text: toCurl(_spec)));
    showAppToast(context, 'Copied as curl');
  }

  void _newRequest() {
    _loadSpec(RequestSpec());
    setState(() => _result = null);
    _urlFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      // Decide on the width actually left for the editor/response area.
      final mainWidth = c.maxWidth - (wide && _sidebar ? 281 : 0);
      final sideBySide = mainWidth >= 820;
      final gutter = c.maxWidth < 720 ? AppDesign.gutterCompact : AppDesign.gutterExpanded;

      HistoryPanel history() => HistoryPanel(
            entries: _history,
            onNew: () {
              _newRequest();
              if (!wide) Navigator.of(context).maybePop();
            },
            onSelect: (e) {
              _loadSpec(e.spec.copy());
              if (!wide) Navigator.of(context).maybePop();
            },
            onDelete: (e) {
              setState(() => _history.remove(e));
              _store.save(_history);
            },
            onRename: (e, name) {
              setState(() => e.name = name);
              _store.save(_history);
            },
            onClear: () {
              // Named entries are the user's saved requests; clearing keeps them.
              setState(() => _history.removeWhere((e) => !e.isNamed));
              _store.save(_history);
            },
          );

      final editor = RequestEditor(
        key: ValueKey('editor-$_generation'),
        spec: _spec,
        lowLevelOptions: _transport.supportsLowLevelOptions,
        onChanged: () => setState(() {}),
      );
      final response = ResponseView(result: _result, loading: _loading);

      // Phones: one card at a time (Request | Response) so the editor keeps
      // the full height, even with the on-screen keyboard up.
      _compact = c.maxWidth < 600;

      final main = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (WindowChrome.active) _titleBar(context, wide, gutter),
          _header(context, wide, gutter),
          if (_compact)
            Padding(
              padding: EdgeInsets.fromLTRB(gutter, 0, gutter, 10),
              child: _paneSwitch(context),
            ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.fromLTRB(gutter, _compact ? 0 : 4, gutter, gutter),
              child: _compact
                  // IndexedStack keeps the editor's state (and text) alive.
                  ? IndexedStack(
                      index: _pane,
                      sizing: StackFit.expand,
                      children: [editor, response],
                    )
                  : sideBySide
                  ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(child: editor),
                      SizedBox(width: gutter * 0.75),
                      Expanded(child: response),
                    ])
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Expanded(flex: 4, child: editor),
                      SizedBox(height: gutter * 0.75),
                      Expanded(flex: 5, child: response),
                    ]),
            ),
          ),
        ],
      );

      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.enter, control: true): _send,
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): _send,
          const SingleActivator(LogicalKeyboardKey.keyN, control: true): _newRequest,
          const SingleActivator(LogicalKeyboardKey.keyL, control: true): () => _urlFocus.requestFocus(),
        },
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: p.canvas,
          drawer: wide ? null : Drawer(width: 300, child: SafeArea(child: history())),
          body: SafeArea(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (wide && _sidebar) ...[
                  SizedBox(width: 280, child: history()),
                  VerticalDivider(width: 1, color: p.border),
                ],
                Expanded(child: main),
              ],
            ),
          ),
        ),
      );
    });
  }

  /// Request | Response switch for phone layouts; the Response label carries
  /// the last status so it's visible without switching.
  Widget _paneSwitch(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme.titleSmall?.copyWith(color: p.label);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final r = _result;
    Widget responseLabel = Text('Response', style: t);
    if (_loading) {
      responseLabel = Row(mainAxisSize: MainAxisSize.min, children: [
        Text('Response', style: t),
        const SizedBox(width: 8),
        const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
      ]);
    } else if (r != null) {
      responseLabel = Row(mainAxisSize: MainAxisSize.min, children: [
        Text('Response', style: t),
        const SizedBox(width: 8),
        Text(r.isError ? 'ERR' : '${r.statusCode}',
            style: AppDesign.mono(context, size: 12.5, color: p.status(r.statusCode))
                .copyWith(fontWeight: FontWeight.w700)),
      ]);
    }
    return SizedBox(
      width: double.infinity,
      child: CupertinoSlidingSegmentedControl<int>(
        groupValue: _pane,
        backgroundColor: p.label.withValues(alpha: dark ? 0.07 : 0.05),
        thumbColor: dark ? const Color(0xff2c3544) : Colors.white,
        padding: const EdgeInsets.all(3),
        children: {
          0: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Text('Request', style: t),
          ),
          1: Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: responseLabel),
        },
        onValueChanged: (v) {
          FocusScope.of(context).unfocus();
          setState(() => _pane = v ?? 0);
        },
      ),
    );
  }

  Widget _sidebarButton(bool wide) => IconButton(
        tooltip: wide ? (_sidebar ? 'Hide sidebar' : 'Show sidebar') : 'History',
        icon: const Icon(AppIcons.sidebar),
        onPressed: () =>
            wide ? setState(() => _sidebar = !_sidebar) : _scaffoldKey.currentState?.openDrawer(),
      );

  List<Widget> _actions() => [
        IconButton(
          tooltip: 'Import curl command',
          icon: const Icon(AppIcons.import),
          onPressed: _importDialog,
        ),
        IconButton(
          tooltip: 'Copy as curl',
          icon: const Icon(AppIcons.terminal),
          onPressed: _copyCurl,
        ),
        IconButton(
          tooltip: widget.isDark ? 'Light appearance' : 'Dark appearance',
          icon: Icon(widget.isDark ? AppIcons.sun : AppIcons.moon),
          onPressed: widget.onToggleTheme,
        ),
      ];

  /// Desktops where gcurl draws the title bar (window_chrome.dart): the sidebar and action
  /// buttons move up into it, clear of the caption buttons; its empty room moves the window.
  Widget _titleBar(BuildContext context, bool wide, double gutter) {
    return SizedBox(
      height: WindowChrome.height,
      child: Stack(
        children: [
          const Positioned.fill(child: WindowDragArea()),
          Row(
            children: [
              // With the sidebar open, buttons in the window's top left corner are over it.
              if (!(wide && _sidebar)) const WindowInset.leading(),
              SizedBox(width: wide ? gutter - 8 : 8),
              _sidebarButton(wide),
              const Spacer(),
              ..._actions(),
              const SizedBox(width: 4),
              const WindowInset.trailing(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool wide, double gutter) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    // In the title bar instead, where gcurl draws one.
    final chrome = WindowChrome.active;
    final actions = _actions();

    final sendButton = narrow
        ? IconButton.filled(
            style: IconButton.styleFrom(
              minimumSize: const Size(44, 44),
              // The global iconButtonTheme tints icons secondaryLabel; a filled
              // button needs the on-primary color instead.
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              backgroundColor: Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDesign.radiusButton)),
            ),
            tooltip: _loading ? 'Cancel' : 'Send',
            onPressed: _loading ? _cancel : _send,
            icon: Icon(_loading ? AppIcons.stop : AppIcons.send, size: 18),
          )
        : FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size(108, 44)),
            onPressed: _loading ? _cancel : _send,
            icon: _loading
                ? const SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(AppIcons.send, size: 16),
            label: Text(_loading ? 'Cancel' : 'Send'),
          );

    return Padding(
      padding: chrome
          ? EdgeInsets.fromLTRB(gutter, 2, gutter, 14)
          : EdgeInsets.fromLTRB(wide ? gutter - 8 : 8, 14, gutter, 14),
      child: Row(
        children: [
          if (!chrome) ...[_sidebarButton(wide), const SizedBox(width: 4)],
          Expanded(child: _urlField(context)),
          const SizedBox(width: 10),
          sendButton,
          if (chrome)
            const SizedBox.shrink()
          else if (!narrow) ...[const SizedBox(width: 6), ...actions] else
            PopupMenuButton<int>(
              tooltip: 'More',
              onSelected: (i) => [_importDialog, _copyCurl, widget.onToggleTheme][i](),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 0, child: Text('Import curl command')),
                PopupMenuItem(value: 1, child: Text('Copy as curl')),
                PopupMenuItem(value: 2, child: Text('Toggle appearance')),
              ],
            ),
        ],
      ),
    );
  }

  Widget _urlField(BuildContext context) {
    final p = AppPalette.of(context);
    final methodMenu = PopupMenuButton<String>(
      tooltip: 'Method',
      initialValue: _spec.method,
      position: PopupMenuPosition.under,
      onSelected: (m) => setState(() => _spec.method = m),
      itemBuilder: (_) => [
        for (final m in httpMethods)
          PopupMenuItem(
            value: m,
            height: 38,
            child: Text(m,
                style: AppDesign.mono(context, color: p.method(m)).copyWith(fontWeight: FontWeight.w700)),
          ),
      ],
      child: Container(
        // Phones: hug the method name so the URL keeps the room.
        padding: EdgeInsets.fromLTRB(_compact ? 10 : 14, 0, _compact ? 4 : 8, 0),
        margin: EdgeInsets.only(right: _compact ? 6 : 10),
        decoration: BoxDecoration(border: Border(right: BorderSide(color: p.border))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: _compact ? null : 62,
            child: Text(_spec.method,
                style: AppDesign.mono(context, size: _compact ? 12.5 : 13.5, color: p.method(_spec.method))
                    .copyWith(fontWeight: FontWeight.w700)),
          ),
          Icon(Icons.expand_more_rounded, size: _compact ? 15 : 18, color: p.tertiaryLabel),
        ]),
      ),
    );

    return TextField(
      controller: _url,
      focusNode: _urlFocus,
      style: AppDesign.mono(context, size: 14),
      decoration: InputDecoration(
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
        prefixIcon: methodMenu,
        prefixIconConstraints: const BoxConstraints(minHeight: 44),
        hintText: _compact ? 'URL or curl command' : 'https://api.example.com/path  ·  or paste a curl command',
        suffixIcon: _url.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: Icon(AppIcons.clear, size: 16, color: p.tertiaryLabel),
                onPressed: () => setState(() {
                  _url.clear();
                  _spec.url = '';
                }),
              ),
      ),
      onChanged: (v) {
        final t = v.trimLeft();
        final pasted = v.length - _spec.url.length > 8;
        if (pasted && t.toLowerCase().startsWith('curl ')) {
          // A whole curl command was pasted: import it.
          if (_tryImport(t)) return;
        }
        setState(() => _spec.url = v);
      },
      onSubmitted: (_) => _send(),
    );
  }
}
