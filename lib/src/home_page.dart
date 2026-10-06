import 'package:flutter/material.dart';

import 'app_state.dart';
import 'history_page.dart';
import 'models.dart';
import 'native_bridge.dart';
import 'pick_contact_page.dart';
import 'settings_page.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final _state = AppState.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    // Permissions and the screening role are granted in system screens, so
    // re-read everything whenever we come back.
    if (lifecycle == AppLifecycleState.resumed) _state.refresh();
  }

  void _snack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  // ---- rules ---------------------------------------------------------

  Future<void> _addRule(SilentRule rule) async {
    if (rule.digits.length < 7) {
      _snack('That number is too short to match reliably.');
      return;
    }
    if (_state.rules.contains(rule)) {
      _snack('${rule.name} is already on the list.');
      return;
    }
    await _state.addRule(rule);
    _snack('Calls from ${rule.name} will be silent.');
  }

  Future<void> _removeRule(SilentRule rule) async {
    final index = _state.rules.indexWhere((r) => r.digits == rule.digits);
    await _state.removeRule(rule);
    _snack(
      '${rule.name} removed',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          final restored = [..._state.rules];
          restored.insert(index.clamp(0, restored.length), rule);
          _state.updateRules(restored);
        },
      ),
    );
  }

  Future<void> _changeAction(SilentRule rule) async {
    final canDecline = _state.status.canDeclineCalls;
    final picked = await showModalBottomSheet<SilenceAction>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'When ${rule.name} calls',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            RadioGroup<SilenceAction>(
              groupValue: rule.action,
              onChanged: (value) => Navigator.pop(context, value),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final action in SilenceAction.values)
                    RadioListTile<SilenceAction>(
                      value: action,
                      enabled:
                          action != SilenceAction.reject || canDecline,
                      secondary: Icon(action.icon),
                      title: Text(action.label),
                      subtitle: Text(
                        action == SilenceAction.reject && !canDecline
                            ? 'Needs the call screening role'
                            : action.description,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null && picked != rule.action) {
      await _state.replaceRule(rule.copyWith(action: picked));
    }
  }

  Future<void> _showAddSheet() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.contacts_outlined),
              title: const Text('Choose from contacts'),
              onTap: () => Navigator.pop(context, 'contacts'),
            ),
            ListTile(
              leading: const Icon(Icons.dialpad),
              title: const Text('Enter a number'),
              onTap: () => Navigator.pop(context, 'manual'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;

    if (choice == 'contacts') {
      final rule = await Navigator.push<SilentRule>(
        context,
        MaterialPageRoute(builder: (_) => const PickContactPage()),
      );
      if (rule != null) await _addRule(rule);
    } else {
      final rule = await _promptForNumber();
      if (rule != null) await _addRule(rule);
    }
  }

  Future<SilentRule?> _promptForNumber() {
    final nameController = TextEditingController();
    final numberController = TextEditingController();
    return showDialog<SilentRule>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.dialpad),
        title: const Text('Add a number'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Label (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: numberController,
              keyboardType: TextInputType.phone,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Phone number',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final number = numberController.text.trim();
              if (number.isEmpty) return;
              final name = nameController.text.trim();
              Navigator.pop(
                context,
                SilentRule(name: name.isEmpty ? number : name, number: number),
              );
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  // ---- build ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _state,
      builder: (context, _) {
        final settings = _state.settings;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Silent Caller'),
            actions: [
              IconButton(
                tooltip: 'Silenced calls',
                icon: const Icon(Icons.history),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HistoryPage()),
                ),
              ),
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.tune),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsPage()),
                ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _showAddSheet,
            icon: const Icon(Icons.add),
            label: const Text('Add contact'),
          ),
          body: _state.loading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _state.refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 104),
                    children: [
                      _StatusCard(
                        state: _state,
                        onRequestRole: () async {
                          await NativeBridge.requestScreeningRole();
                          await _state.refresh();
                        },
                        onRequestPermissions: () async {
                          final granted =
                              await NativeBridge.requestPhonePermissions();
                          if (!granted) {
                            _snack(
                              'Denied. Grant it from app settings if the '
                              'prompt no longer appears.',
                            );
                          }
                          await _state.refresh();
                        },
                        onOpenDnd: NativeBridge.openDndSettings,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        color: Theme.of(context).colorScheme.surfaceContainer,
                        child: SwitchListTile(
                          value: settings.enabled,
                          onChanged: (v) => _state.updateSettings(
                            settings.copyWith(enabled: v),
                          ),
                          title: const Text('Silencing'),
                          subtitle: Text(
                            settings.enabled
                                ? 'Rules below are being applied'
                                : 'Paused — everyone rings normally',
                          ),
                          secondary: Icon(
                            settings.enabled
                                ? Icons.notifications_off
                                : Icons.notifications_active,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _QuickToggles(state: _state),
                      const SectionHeader('Silenced contacts'),
                      if (_state.rules.isEmpty)
                        const _EmptyState()
                      else
                        for (final rule in _state.rules)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _RuleCard(
                              rule: rule,
                              dimmed: !settings.enabled,
                              onChangeAction: () => _changeAction(rule),
                              onRemove: () => _removeRule(rule),
                            ),
                          ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

/// Toggles that matter often enough to belong on the home screen.
class _QuickToggles extends StatelessWidget {
  const _QuickToggles({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final settings = state.settings;
    final schedule = settings.schedule;

    return Card(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: Column(
        children: [
          SwitchListTile(
            value: settings.silenceUnknown,
            onChanged: (v) =>
                state.updateSettings(settings.copyWith(silenceUnknown: v)),
            secondary: const Icon(Icons.person_off_outlined),
            title: const Text('Silence unknown callers'),
            subtitle: Text(
              state.status.hasContactsPermission
                  ? 'Anyone not in your contacts'
                  : 'Needs contacts permission to tell who is unknown',
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          SwitchListTile(
            value: settings.repeatBypass,
            onChanged: (v) =>
                state.updateSettings(settings.copyWith(repeatBypass: v)),
            secondary: const Icon(Icons.replay),
            title: const Text('Let repeat callers through'),
            subtitle: Text(
              'A second call within ${settings.repeatWindowMinutes} min rings '
              'normally',
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Active hours'),
            subtitle: Text(
              schedule.enabled
                  ? '${formatTime(context, schedule.start)} — '
                        '${formatTime(context, schedule.end)}'
                        '${schedule.everyDay ? '' : ' · ${formatDays(schedule.days)}'}'
                  : 'Always on',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsPage()),
            ),
          ),
        ],
      ),
    );
  }
}

class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.dimmed,
    required this.onChangeAction,
    required this.onRemove,
  });

  final SilentRule rule;
  final bool dimmed;
  final VoidCallback onChangeAction;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: Card(
        color: scheme.surfaceContainer,
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          leading: InitialAvatar(name: rule.name),
          title: Text(
            rule.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          subtitle: Text(rule.number, maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ActionChipLabel(action: rule.action, onTap: onChangeAction),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Remove',
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surfaceContainerLow,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(
          children: [
            Icon(Icons.person_add_alt, size: 40, color: scheme.outline),
            const SizedBox(height: 12),
            Text(
              'No one is silenced yet',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Text(
              'Add a contact and their calls will arrive without a sound.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Says, in one card, whether the app can actually do its job right now.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.state,
    required this.onRequestRole,
    required this.onRequestPermissions,
    required this.onOpenDnd,
  });

  final AppState state;
  final VoidCallback onRequestRole;
  final VoidCallback onRequestPermissions;
  final VoidCallback onOpenDnd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final status = state.status;
    final count = state.rules.length;

    final (Color bg, Color fg, IconData icon, String title, String body) =
        !state.settings.enabled
        ? (
            scheme.surfaceContainerHighest,
            scheme.onSurfaceVariant,
            Icons.pause_circle_outline,
            'Paused',
            'Silencing is switched off, so every call rings normally. Turn it '
                'back on below or from the quick settings tile.',
          )
        : switch (status.mode) {
            ProtectionMode.screening => (
              scheme.primaryContainer,
              scheme.onPrimaryContainer,
              Icons.verified_user,
              'Active — call screening',
              count == 0
                  ? 'Ready. Add a contact below and their calls will arrive '
                        'without a sound.'
                  : 'Listed contacts are silenced before the phone rings. The '
                        'call still appears on screen and in your call log.',
            ),
            ProtectionMode.ringer => (
              scheme.tertiaryContainer,
              scheme.onTertiaryContainer,
              Icons.volume_off,
              'Active — fallback mode',
              'The ringer is muted when a listed contact calls. A short burst '
                  'of ringtone can slip through, and calls cannot be declined.',
            ),
            ProtectionMode.none => (
              scheme.errorContainer,
              scheme.onErrorContainer,
              Icons.warning_amber_rounded,
              'Not active yet',
              'Grant one of the permissions below so incoming calls can be '
                  'silenced.',
            ),
          };

    final actions = <Widget>[
      if (status.screeningSupported &&
          status.screeningRoleAvailable &&
          !status.hasScreeningRole)
        FilledButton.tonalIcon(
          onPressed: onRequestRole,
          icon: const Icon(Icons.shield_outlined),
          label: const Text('Set as call screening app'),
        ),
      if (status.needsFallbackSetup && !status.hasPhonePermissions)
        FilledButton.tonalIcon(
          onPressed: onRequestPermissions,
          icon: const Icon(Icons.phone_outlined),
          label: const Text('Allow phone access'),
        ),
      if (status.needsFallbackSetup && !status.hasDndAccess)
        FilledButton.tonalIcon(
          onPressed: onOpenDnd,
          icon: const Icon(Icons.do_not_disturb_on_outlined),
          label: const Text('Allow Do Not Disturb access'),
        ),
    ];

    final bodyStyle = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: fg);

    return Card(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: fg, size: 28),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(body, style: bodyStyle),
            if (state.settings.enabled &&
                status.mode != ProtectionMode.none &&
                count > 0) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatPill(
                    fg: fg,
                    icon: Icons.people_outline,
                    label: '$count contact${count == 1 ? '' : 's'}',
                  ),
                  if (state.settings.silenceUnknown)
                    StatPill(
                      fg: fg,
                      icon: Icons.person_off_outlined,
                      label: 'Unknown callers',
                    ),
                  if (state.settings.schedule.enabled)
                    StatPill(
                      fg: fg,
                      icon: Icons.schedule,
                      label:
                          '${formatTime(context, state.settings.schedule.start)}'
                          '–${formatTime(context, state.settings.schedule.end)}',
                    ),
                ],
              ),
            ],
            if (!status.screeningSupported && status.sdkInt > 0) ...[
              const SizedBox(height: 10),
              Text(
                'This device runs Android API ${status.sdkInt}; the gapless '
                'screening path needs Android 10 or newer.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: fg),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}
