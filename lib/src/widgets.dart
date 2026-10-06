import 'package:flutter/material.dart';

import 'models.dart';

/// Small caps label that separates the sections of a long settings list.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Avatar with the contact's initial, tinted from their name so a long list
/// stays scannable.
class InitialAvatar extends StatelessWidget {
  const InitialAvatar({super.key, required this.name, this.radius = 22});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final hue = (name.hashCode.abs() % 360).toDouble();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = HSLColor.fromAHSL(
      1,
      hue,
      0.42,
      dark ? 0.32 : 0.86,
    ).toColor();
    final foreground = HSLColor.fromAHSL(
      1,
      hue,
      0.55,
      dark ? 0.9 : 0.28,
    ).toColor();

    final initial = name.trim().isEmpty
        ? '?'
        : name.trim().substring(0, 1).toUpperCase();

    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Text(
        initial,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w600,
          fontSize: radius * 0.8,
        ),
      ),
    );
  }
}

/// Tappable chip showing what happens when this contact calls.
class ActionChipLabel extends StatelessWidget {
  const ActionChipLabel({super.key, required this.action, required this.onTap});

  final SilenceAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color bg, Color fg) = switch (action) {
      SilenceAction.silent => (scheme.secondaryContainer, scheme.onSecondaryContainer),
      SilenceAction.vibrate => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      SilenceAction.reject => (scheme.errorContainer, scheme.onErrorContainer),
    };

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(action.icon, size: 15, color: fg),
              const SizedBox(width: 5),
              Text(
                action.label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact fact shown inside the status card.
class StatPill extends StatelessWidget {
  const StatPill({
    super.key,
    required this.fg,
    required this.icon,
    required this.label,
  });

  final Color fg;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

String formatTime(BuildContext context, TimeOfDay time) =>
    time.format(context);

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String dayName(int isoDay) => _dayNames[(isoDay - 1).clamp(0, 6)];

/// "Every day", "Weekdays", or a short list like "Mon, Tue, Fri".
String formatDays(Set<int> days) {
  if (days.length == 7) return 'Every day';
  if (days.isEmpty) return 'No days selected';
  if (days.length == 5 && days.containsAll({1, 2, 3, 4, 5})) return 'Weekdays';
  if (days.length == 2 && days.containsAll({6, 7})) return 'Weekends';
  final sorted = days.toList()..sort();
  return sorted.map(dayName).join(', ');
}
