import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/build_info.dart';
import '../desktop/window_chrome.dart';
import '../models/request_spec.dart';
import 'design.dart';

/// Sidebar: brand, New request, filter, and the request history.
class HistoryPanel extends StatefulWidget {
  const HistoryPanel({
    super.key,
    required this.entries,
    required this.onSelect,
    required this.onDelete,
    required this.onRename,
    required this.onClear,
    required this.onNew,
  });

  final List<HistoryEntry> entries;
  final ValueChanged<HistoryEntry> onSelect;
  final ValueChanged<HistoryEntry> onDelete;

  /// Called with the new name; an empty name removes it.
  final void Function(HistoryEntry entry, String name) onRename;
  final VoidCallback onClear;
  final VoidCallback onNew;

  @override
  State<HistoryPanel> createState() => _HistoryPanelState();
}

class _HistoryPanelState extends State<HistoryPanel> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final q = _filter.toLowerCase();
    final list = widget.entries
        .where((e) =>
            q.isEmpty ||
            e.name.toLowerCase().contains(q) ||
            e.spec.url.toLowerCase().contains(q) ||
            e.spec.method.toLowerCase().contains(q))
        .toList();
    // Named entries are pinned in their own section, in name order so each
    // keeps a stable position; the rest stay most-recent-first.
    final saved = list.where((e) => e.isNamed).toList()
      ..sort((a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : b.time.compareTo(a.time);
      });
    final recent = list.where((e) => !e.isNamed).toList();

    Widget row(HistoryEntry e) => _HistoryRow(
          key: ObjectKey(e),
          entry: e,
          onTap: () => widget.onSelect(e),
          onDelete: () => widget.onDelete(e),
          onRename: () => _rename(e),
        );

    return ColoredBox(
      color: p.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Where gcurl draws the title bar (window_chrome.dart), the sidebar's top moves the
          // window; buttons in the window's top left corner (macOS) get a row of their own.
          if (WindowChrome.startsWithButtons) const WindowTitleBar(),
          Stack(
            children: [
              const Positioned.fill(child: WindowDragArea()),
              ListenableBuilder(
                listenable: WindowChrome.fullScreen,
                builder: (context, _) => IgnorePointer(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      WindowChrome.startsWithButtons && !WindowChrome.fullScreen.value ? 4 : 18,
                      18,
                      16,
                    ),
                    child: const AppBrandTitle(),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: FilledButton.icon(
              onPressed: widget.onNew,
              icon: const Icon(AppIcons.add, size: 18),
              label: const Text('New request'),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(AppIcons.search, size: 16),
                prefixIconConstraints: BoxConstraints(minWidth: 36),
                hintText: 'Filter',
              ),
              onChanged: (v) => setState(() => _filter = v),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              children: [
                if (saved.isNotEmpty) ...[
                  const _SectionHeader(label: 'Saved'),
                  for (final e in saved) row(e),
                ],
                _SectionHeader(
                  label: 'History',
                  action: IconButton(
                    tooltip: 'Clear history',
                    icon: const Icon(AppIcons.delete, size: 16),
                    onPressed: widget.entries.any((e) => !e.isNamed) ? _confirmClear : null,
                  ),
                ),
                if (recent.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                    child: Text(
                      list.isEmpty && widget.entries.isNotEmpty
                          ? 'No requests match.'
                          : 'Requests you send appear here.',
                      style: t.bodySmall,
                    ),
                  ),
                for (final e in recent) row(e),
              ],
            ),
          ),
          const _VersionFooter(),
        ],
      ),
    );
  }

  Future<void> _rename(HistoryEntry entry) async {
    final name = await showDialog<String>(
      context: context,
      builder: (c) => _RenameDialog(initial: entry.name),
    );
    if (name != null && name != entry.name) widget.onRename(entry, name);
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
            'Unnamed requests will be removed. This cannot be undone. Saved requests are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppPalette.of(c).danger),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok == true) widget.onClear();
  }
}

/// Label above a group of rows, with an optional trailing action.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label, this.action});
  final String label;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(child: AppFieldLabel(label)),
            ?action,
          ],
        ),
      ),
    );
  }
}

/// App version and build commit; tap to copy.
class _VersionFooter extends StatelessWidget {
  const _VersionFooter();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return FutureBuilder<BuildInfo>(
      future: BuildInfo.load(),
      builder: (context, snap) {
        final info = snap.data;
        if (info == null) return const SizedBox(height: 36);
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Tooltip(
            message: '${info.full}\nClick to copy',
            child: InkWell(
              borderRadius: BorderRadius.circular(AppDesign.radiusControl),
              onTap: () {
                Clipboard.setData(ClipboardData(text: info.full));
                showAppToast(context, 'Version copied');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                child: Text(
                  info.label,
                  style: AppDesign.mono(context, size: 11.5, color: p.tertiaryLabel),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Asks for a history entry's name; pops the trimmed text (empty = no name).
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _ctl = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _ctl.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Name request'),
      content: SizedBox(
        width: 320,
        child: TextField(
          controller: _ctl,
          autofocus: true,
          maxLength: 60,
          decoration: const InputDecoration(hintText: 'Name (leave empty to remove)'),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        TextButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}

class _HistoryRow extends StatefulWidget {
  const _HistoryRow({
    super.key,
    required this.entry,
    required this.onTap,
    required this.onDelete,
    required this.onRename,
  });
  final HistoryEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final VoidCallback onRename;

  @override
  State<_HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<_HistoryRow> {
  bool _hover = false;
  Offset? _pressAt;

  Future<void> _showMenu() async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final box = context.findRenderObject() as RenderBox;
    final at = _pressAt ?? box.localToGlobal(box.size.center(Offset.zero));
    final danger = AppPalette.of(context).danger;
    final action = await showMenu<VoidCallback>(
      context: context,
      position: RelativeRect.fromRect(at & Size.zero, Offset.zero & overlay.size),
      items: [
        PopupMenuItem(
          value: widget.onRename,
          child: Text(widget.entry.isNamed ? 'Rename' : 'Add name'),
        ),
        PopupMenuItem(
          value: widget.onDelete,
          child: Text('Remove', style: TextStyle(color: danger)),
        ),
      ],
    );
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final t = Theme.of(context).textTheme;
    final e = widget.entry;
    final uri = _displayUrl(e.spec.url);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: InkWell(
        onTap: widget.onTap,
        // Touch has no hover buttons, so long-press (and right-click) opens
        // a menu with the same actions.
        onTapDown: (d) => _pressAt = d.globalPosition,
        onSecondaryTapDown: (d) => _pressAt = d.globalPosition,
        onLongPress: _showMenu,
        onSecondaryTap: _showMenu,
        borderRadius: BorderRadius.circular(AppDesign.radiusControl),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                child: Text(
                  e.spec.method == 'DELETE' ? 'DEL' : e.spec.method,
                  style: AppDesign.mono(context, size: 11.5, color: p.method(e.spec.method))
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.isNamed ? e.name : uri.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(color: p.label, fontWeight: FontWeight.w600)),
                    Text(e.isNamed ? '${uri.$1}${uri.$2}' : uri.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (_hover) ...[
                IconButton(
                  tooltip: e.isNamed ? 'Rename' : 'Add name',
                  icon: const Icon(AppIcons.rename, size: 14),
                  onPressed: widget.onRename,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  padding: EdgeInsets.zero,
                ),
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(AppIcons.close, size: 14),
                  onPressed: widget.onDelete,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  padding: EdgeInsets.zero,
                ),
              ] else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (e.statusCode != null)
                      Text(
                        e.statusCode == 0 ? 'ERR' : '${e.statusCode}',
                        style: AppDesign.mono(context, size: 11.5, color: p.status(e.statusCode!))
                            .copyWith(fontWeight: FontWeight.w700),
                      ),
                    Text(_ago(e.time), style: t.bodySmall?.copyWith(fontSize: 11)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// (host, path) for a compact two-line display.
(String, String) _displayUrl(String url) {
  try {
    final u = Uri.parse(url.contains('://') ? url : 'http://$url');
    final path = u.path.isEmpty ? '/' : u.path;
    return (u.host.isEmpty ? url : u.host, path + (u.hasQuery ? '?${u.query}' : ''));
  } catch (_) {
    return (url, '');
  }
}

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'now';
  if (d.inHours < 1) return '${d.inMinutes}m';
  if (d.inDays < 1) return '${d.inHours}h';
  if (d.inDays < 30) return '${d.inDays}d';
  return '${t.month}/${t.day}';
}
