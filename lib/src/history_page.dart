import 'package:flutter/material.dart';

import 'models.dart';
import 'native_bridge.dart';
import 'widgets.dart';

/// Calls the app actually silenced — the only honest proof that it works.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<SilenceEvent> _events = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final events = await NativeBridge.log();
    if (mounted) {
      setState(() {
        _events = events;
        _loading = false;
      });
    }
  }

  Future<void> _clear() async {
    await NativeBridge.clearLog();
    await _load();
  }

  String _timestamp(DateTime at) {
    final now = DateTime.now();
    final time = TimeOfDay.fromDateTime(at).format(context);
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(at.year, at.month, at.day);
    final difference = today.difference(day).inDays;

    return switch (difference) {
      0 => 'Today, $time',
      1 => 'Yesterday, $time',
      < 7 => '${dayName(at.weekday)}, $time',
      _ => '${at.day}/${at.month}/${at.year}, $time',
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Silenced calls'),
        actions: [
          if (_events.isNotEmpty)
            IconButton(
              onPressed: _clear,
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear history',
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _events.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.history_toggle_off, size: 44, color: scheme.outline),
                    const SizedBox(height: 14),
                    Text(
                      'Nothing silenced yet',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'When someone on your list calls, it shows up here.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _events.length,
              itemBuilder: (context, i) {
                final event = _events[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: scheme.surfaceContainer,
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                      leading: InitialAvatar(name: event.name),
                      title: Text(
                        event.name.isEmpty ? event.number : event.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        '${event.number}\n${_timestamp(event.at)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      isThreeLine: true,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Icon(
                            event.action.icon,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            event.gapless ? 'no ring' : 'muted',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
