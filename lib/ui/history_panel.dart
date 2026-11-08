import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/build_info.dart';
import '../models/request_spec.dart';
import 'design.dart';

/// Sidebar: brand, New request, filter, and the request history.
class HistoryPanel extends StatefulWidget {
  const HistoryPanel({
    super.key,
    required this.entries,
    required this.onSelect,
    required this.onDelete,
    required this.onClear,
    required this.onNew,
  });

  final List<HistoryEntry> entries;
  final ValueChanged<HistoryEntry> onSelect;
  final ValueChanged<HistoryEntry> onDelete;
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
            e.spec.url.toLowerCase().contains(q) ||
            e.spec.method.toLowerCase().contains(q))
        .toList();

    return ColoredBox(
      color: p.sidebar,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: AppBrandTitle(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: FilledButton.icon(
              onPressed: widget.onNew,
              icon: const Icon(AppIcons.add, size: 18),
              label: const Text('New request'),
            ),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 8, 6),
            child: Row(
              children: [
                const Expanded(child: AppFieldLabel('History')),
                IconButton(
                  tooltip: 'Clear history',
                  icon: const Icon(AppIcons.delete, size: 16),
                  onPressed: widget.entries.isEmpty ? null : _confirmClear,
                ),
              ],
            ),
          ),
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
          const SizedBox(height: 8),
          Expanded(
            child: list.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      widget.entries.isEmpty
                          ? 'Requests you send appear here.'
                          : 'No requests match.',
                      style: t.bodySmall,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                    itemCount: list.length,
                    itemBuilder: (context, i) => _HistoryRow(
                      entry: list[i],
                      onTap: () => widget.onSelect(list[i]),
                      onDelete: () => widget.onDelete(list[i]),
                    ),
                  ),
          ),
          const _VersionFooter(),
        ],
      ),
    );
  }

  Future<void> _confirmClear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('All saved requests will be removed. This cannot be undone.'),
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

class _HistoryRow extends StatefulWidget {
  const _HistoryRow({required this.entry, required this.onTap, required this.onDelete});
  final HistoryEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  State<_HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<_HistoryRow> {
  bool _hover = false;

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
                    Text(uri.$1,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall?.copyWith(color: p.label, fontWeight: FontWeight.w600)),
                    Text(uri.$2,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (_hover)
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(AppIcons.close, size: 14),
                  onPressed: widget.onDelete,
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  padding: EdgeInsets.zero,
                )
              else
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
