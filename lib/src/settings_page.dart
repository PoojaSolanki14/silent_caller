import 'package:flutter/material.dart';

import 'app_state.dart';
import 'models.dart';
import 'native_bridge.dart';
import 'widgets.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with WidgetsBindingObserver {
  final _state = AppState.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _state.refreshStatus();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  AppSettings get _settings => _state.settings;

  Future<void> _update(AppSettings next) => _state.updateSettings(next);

  // ---- schedule ------------------------------------------------------

  Future<void> _pickTime({required bool isStart}) async {
    final schedule = _settings.schedule;
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? schedule.start : schedule.end,
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    await _update(
      _settings.copyWith(
        schedule: isStart
            ? schedule.copyWith(startMinute: minutes)
            : schedule.copyWith(endMinute: minutes),
      ),
    );
  }

  Future<void> _toggleDay(int isoDay) async {
    final days = {..._settings.schedule.days};
    if (!days.remove(isoDay)) days.add(isoDay);
    if (days.isEmpty) {
      _snack('Pick at least one day, or turn active hours off.');
      return;
    }
    await _update(
      _settings.copyWith(schedule: _settings.schedule.copyWith(days: days)),
    );
  }

  // ---- auto reply ----------------------------------------------------

  Future<void> _editAutoReplyMessage() async {
    final controller = TextEditingController(text: _settings.autoReplyMessage);
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.sms_outlined),
        title: const Text('Auto-reply message'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (text != null && text.isNotEmpty) {
      await _update(_settings.copyWith(autoReplyMessage: text));
    }
  }

  Future<void> _toggleAutoReply(bool value) async {
    if (value && !_state.status.hasSmsPermission) {
      final granted = await NativeBridge.requestSmsPermission();
      await _state.refreshStatus();
      if (!granted) {
        _snack('SMS permission is needed to text people back.');
        return;
      }
    }
    await _update(_settings.copyWith(autoReplyEnabled: value));
  }

  Future<void> _toggleNotify(bool value) async {
    if (value && !_state.status.hasNotificationPermission) {
      final granted = await NativeBridge.requestNotificationPermission();
      await _state.refreshStatus();
      if (!granted) {
        _snack('Notification permission is needed to tell you afterwards.');
        return;
      }
    }
    await _update(_settings.copyWith(notifyOnSilence: value));
  }

  // ---- backup --------------------------------------------------------

  Future<void> _export() async {
    final ok = await NativeBridge.exportBackup();
    _snack(ok ? 'Backup saved.' : 'Backup was not saved.');
  }

  Future<void> _import() async {
    final (result, count) = await NativeBridge.importBackup();
    switch (result) {
      case ImportResult.restored:
        await _state.refresh();
        _snack('Restored $count contact${count == 1 ? '' : 's'}.');
      case ImportResult.cancelled:
        break;
      case ImportResult.failed:
        _snack("That file isn't a Silent Caller backup.");
    }
  }

  // ---- build ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) {
        final settings = _settings;
        final schedule = settings.schedule;
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              // ---- active hours ------------------------------------
              const SectionHeader('Active hours'),
              Card(
                color: scheme.surfaceContainer,
                child: Column(
                  children: [
                    SwitchListTile(
                      value: schedule.enabled,
                      onChanged: (v) => _update(
                        settings.copyWith(schedule: schedule.copyWith(enabled: v)),
                      ),
                      secondary: const Icon(Icons.schedule),
                      title: const Text('Only silence at certain times'),
                      subtitle: Text(
                        schedule.enabled
                            ? 'Outside these hours everyone rings normally'
                            : 'Silencing applies around the clock',
                      ),
                    ),
                    if (schedule.enabled) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      Row(
                        children: [
                          Expanded(
                            child: ListTile(
                              title: const Text('From'),
                              subtitle: Text(
                                formatTime(context, schedule.start),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              onTap: () => _pickTime(isStart: true),
                            ),
                          ),
                          Expanded(
                            child: ListTile(
                              title: const Text('Until'),
                              subtitle: Text(
                                formatTime(context, schedule.end),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              onTap: () => _pickTime(isStart: false),
                            ),
                          ),
                        ],
                      ),
                      if (schedule.wrapsMidnight)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.nights_stay_outlined,
                                size: 16,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'This window runs overnight.',
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (var day = 1; day <= 7; day++)
                              FilterChip(
                                label: Text(dayName(day)),
                                selected: schedule.days.contains(day),
                                onSelected: (_) => _toggleDay(day),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // ---- repeat callers ----------------------------------
              const SectionHeader('Repeat callers'),
              Card(
                color: scheme.surfaceContainer,
                child: Column(
                  children: [
                    SwitchListTile(
                      value: settings.repeatBypass,
                      onChanged: (v) =>
                          _update(settings.copyWith(repeatBypass: v)),
                      secondary: const Icon(Icons.replay),
                      title: const Text('Let repeat callers through'),
                      subtitle: const Text(
                        'Someone calling straight back is treated as urgent',
                      ),
                    ),
                    if (settings.repeatBypass) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Row(
                          children: [
                            const Expanded(child: Text('Within')),
                            Text(
                              '${settings.repeatWindowMinutes} min',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                      Slider(
                        value: settings.repeatWindowMinutes.toDouble(),
                        min: 1,
                        max: 15,
                        divisions: 14,
                        label: '${settings.repeatWindowMinutes} min',
                        onChanged: (v) => _update(
                          settings.copyWith(repeatWindowMinutes: v.round()),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // ---- after the fact ----------------------------------
              const SectionHeader('After a silenced call'),
              Card(
                color: scheme.surfaceContainer,
                child: Column(
                  children: [
                    SwitchListTile(
                      value:
                          settings.notifyOnSilence &&
                          _state.status.hasNotificationPermission,
                      onChanged: _toggleNotify,
                      secondary: const Icon(Icons.notifications_outlined),
                      title: const Text('Notify me'),
                      subtitle: const Text(
                        'A quiet notification so you never miss it entirely',
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    SwitchListTile(
                      value:
                          settings.autoReplyEnabled &&
                          _state.status.hasSmsPermission,
                      onChanged: _toggleAutoReply,
                      secondary: const Icon(Icons.sms_outlined),
                      title: const Text('Text them back'),
                      subtitle: const Text(
                        'Only for contacts on your list, never unknown numbers',
                      ),
                    ),
                    if (settings.autoReplyEnabled) ...[
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.edit_outlined),
                        title: const Text('Message'),
                        subtitle: Text(settings.autoReplyMessage),
                        onTap: _editAutoReplyMessage,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Each auto-reply is a normal SMS and may cost '
                                'you the price of a text.',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // ---- backup ------------------------------------------
              const SectionHeader('Backup'),
              Card(
                color: scheme.surfaceContainer,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.upload_file_outlined),
                      title: const Text('Export to a file'),
                      subtitle: const Text('Your list and settings as JSON'),
                      onTap: _export,
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: const Text('Restore from a file'),
                      subtitle: const Text('Replaces the current list'),
                      onTap: _import,
                    ),
                  ],
                ),
              ),

              // ---- shortcuts ---------------------------------------
              const SectionHeader('Shortcuts'),
              Card(
                color: scheme.surfaceContainerLow,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(Icons.dashboard_customize_outlined, color: scheme.primary),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Add the Silent Caller tile to your quick settings '
                          'to pause and resume from the notification shade.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
