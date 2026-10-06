import 'package:flutter/material.dart';

/// What happens to a call from a listed contact.
enum SilenceAction {
  silent('silent', 'Silent', Icons.notifications_off_outlined),
  vibrate('vibrate', 'Vibrate', Icons.vibration),
  reject('reject', 'Decline', Icons.call_end_outlined);

  const SilenceAction(this.wire, this.label, this.icon);

  final String wire;
  final String label;
  final IconData icon;

  String get description => switch (this) {
    SilenceAction.silent => 'Arrives with no sound at all',
    SilenceAction.vibrate => 'No ringtone, phone buzzes instead',
    SilenceAction.reject => 'Call is declined immediately',
  };

  static SilenceAction parse(String? raw) => SilenceAction.values.firstWhere(
    (a) => a.wire == raw,
    orElse: () => SilenceAction.silent,
  );
}

/// A contact whose calls should not ring normally.
class SilentRule {
  const SilentRule({
    required this.name,
    required this.number,
    this.action = SilenceAction.silent,
  });

  final String name;
  final String number;
  final SilenceAction action;

  /// Digits only — how the native side compares numbers.
  String get digits => number.replaceAll(RegExp(r'[^0-9]'), '');

  SilentRule copyWith({String? name, String? number, SilenceAction? action}) =>
      SilentRule(
        name: name ?? this.name,
        number: number ?? this.number,
        action: action ?? this.action,
      );

  factory SilentRule.fromJson(Map<String, dynamic> json) => SilentRule(
    name: (json['name'] as String?) ?? '',
    number: (json['number'] as String?) ?? '',
    action: SilenceAction.parse(json['action'] as String?),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'number': number,
    'action': action.wire,
  };

  @override
  bool operator ==(Object other) => other is SilentRule && other.digits == digits;

  @override
  int get hashCode => digits.hashCode;
}

/// The window during which silencing is allowed to happen at all.
class Schedule {
  const Schedule({
    this.enabled = false,
    this.startMinute = 22 * 60,
    this.endMinute = 7 * 60,
    this.days = const {1, 2, 3, 4, 5, 6, 7},
  });

  final bool enabled;

  /// Minutes past midnight.
  final int startMinute;
  final int endMinute;

  /// ISO weekdays, 1 = Monday .. 7 = Sunday.
  final Set<int> days;

  TimeOfDay get start =>
      TimeOfDay(hour: startMinute ~/ 60, minute: startMinute % 60);
  TimeOfDay get end => TimeOfDay(hour: endMinute ~/ 60, minute: endMinute % 60);

  /// True for windows that run past midnight, e.g. 22:00 to 07:00.
  bool get wrapsMidnight => startMinute > endMinute;

  bool get everyDay => days.length == 7;

  Schedule copyWith({
    bool? enabled,
    int? startMinute,
    int? endMinute,
    Set<int>? days,
  }) => Schedule(
    enabled: enabled ?? this.enabled,
    startMinute: startMinute ?? this.startMinute,
    endMinute: endMinute ?? this.endMinute,
    days: days ?? this.days,
  );

  factory Schedule.fromJson(Map<String, dynamic> json) => Schedule(
    enabled: json['enabled'] as bool? ?? false,
    startMinute: (json['startMinute'] as num?)?.toInt() ?? 22 * 60,
    endMinute: (json['endMinute'] as num?)?.toInt() ?? 7 * 60,
    days:
        (json['days'] as List<dynamic>?)
            ?.map((e) => (e as num).toInt())
            .toSet() ??
        const {1, 2, 3, 4, 5, 6, 7},
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'startMinute': startMinute,
    'endMinute': endMinute,
    'days': days.toList()..sort(),
  };
}

class AppSettings {
  const AppSettings({
    this.enabled = true,
    this.silenceUnknown = false,
    this.repeatBypass = true,
    this.repeatWindowMinutes = 3,
    this.schedule = const Schedule(),
    this.autoReplyEnabled = false,
    this.autoReplyMessage = "Can't talk right now - I'll call you back.",
    this.notifyOnSilence = true,
  });

  final bool enabled;
  final bool silenceUnknown;
  final bool repeatBypass;
  final int repeatWindowMinutes;
  final Schedule schedule;
  final bool autoReplyEnabled;
  final String autoReplyMessage;
  final bool notifyOnSilence;

  AppSettings copyWith({
    bool? enabled,
    bool? silenceUnknown,
    bool? repeatBypass,
    int? repeatWindowMinutes,
    Schedule? schedule,
    bool? autoReplyEnabled,
    String? autoReplyMessage,
    bool? notifyOnSilence,
  }) => AppSettings(
    enabled: enabled ?? this.enabled,
    silenceUnknown: silenceUnknown ?? this.silenceUnknown,
    repeatBypass: repeatBypass ?? this.repeatBypass,
    repeatWindowMinutes: repeatWindowMinutes ?? this.repeatWindowMinutes,
    schedule: schedule ?? this.schedule,
    autoReplyEnabled: autoReplyEnabled ?? this.autoReplyEnabled,
    autoReplyMessage: autoReplyMessage ?? this.autoReplyMessage,
    notifyOnSilence: notifyOnSilence ?? this.notifyOnSilence,
  );

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
    enabled: json['enabled'] as bool? ?? true,
    silenceUnknown: json['silenceUnknown'] as bool? ?? false,
    repeatBypass: json['repeatBypass'] as bool? ?? true,
    repeatWindowMinutes: (json['repeatWindowMinutes'] as num?)?.toInt() ?? 3,
    schedule: json['schedule'] == null
        ? const Schedule()
        : Schedule.fromJson(json['schedule'] as Map<String, dynamic>),
    autoReplyEnabled: json['autoReplyEnabled'] as bool? ?? false,
    autoReplyMessage:
        (json['autoReplyMessage'] as String?)?.trim().isNotEmpty == true
        ? json['autoReplyMessage'] as String
        : "Can't talk right now - I'll call you back.",
    notifyOnSilence: json['notifyOnSilence'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'silenceUnknown': silenceUnknown,
    'repeatBypass': repeatBypass,
    'repeatWindowMinutes': repeatWindowMinutes,
    'schedule': schedule.toJson(),
    'autoReplyEnabled': autoReplyEnabled,
    'autoReplyMessage': autoReplyMessage,
    'notifyOnSilence': notifyOnSilence,
  };
}

/// One call that was actually silenced, recorded natively.
class SilenceEvent {
  const SilenceEvent({
    required this.name,
    required this.number,
    required this.action,
    required this.method,
    required this.at,
  });

  final String name;
  final String number;
  final SilenceAction action;

  /// `screening` = silenced before it rang. `ringer` = ringer was muted.
  final String method;
  final DateTime at;

  bool get gapless => method == 'screening';

  factory SilenceEvent.fromJson(Map<String, dynamic> json) => SilenceEvent(
    name: (json['name'] as String?) ?? '',
    number: (json['number'] as String?) ?? '',
    action: SilenceAction.parse(json['action'] as String?),
    method: (json['method'] as String?) ?? '',
    at: DateTime.fromMillisecondsSinceEpoch((json['at'] as num?)?.toInt() ?? 0),
  );
}

enum ProtectionMode {
  /// Android 10+ with the call screening role: silenced before the first ring.
  screening,

  /// Older path: ringer muted a moment after the call arrives.
  ringer,

  /// Nothing is wired up yet.
  none,
}

class NativeStatus {
  const NativeStatus({
    required this.sdkInt,
    required this.screeningSupported,
    required this.screeningRoleAvailable,
    required this.hasScreeningRole,
    required this.hasPhonePermissions,
    required this.hasContactsPermission,
    required this.hasNotificationPermission,
    required this.hasSmsPermission,
    required this.hasDndAccess,
  });

  final int sdkInt;
  final bool screeningSupported;
  final bool screeningRoleAvailable;
  final bool hasScreeningRole;
  final bool hasPhonePermissions;
  final bool hasContactsPermission;
  final bool hasNotificationPermission;
  final bool hasSmsPermission;
  final bool hasDndAccess;

  static const unknown = NativeStatus(
    sdkInt: 0,
    screeningSupported: false,
    screeningRoleAvailable: false,
    hasScreeningRole: false,
    hasPhonePermissions: false,
    hasContactsPermission: false,
    hasNotificationPermission: false,
    hasSmsPermission: false,
    hasDndAccess: false,
  );

  factory NativeStatus.fromMap(Map<dynamic, dynamic> map) => NativeStatus(
    sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
    screeningSupported: map['screeningSupported'] as bool? ?? false,
    screeningRoleAvailable: map['screeningRoleAvailable'] as bool? ?? false,
    hasScreeningRole: map['hasScreeningRole'] as bool? ?? false,
    hasPhonePermissions: map['hasPhonePermissions'] as bool? ?? false,
    hasContactsPermission: map['hasContactsPermission'] as bool? ?? false,
    hasNotificationPermission: map['hasNotificationPermission'] as bool? ?? false,
    hasSmsPermission: map['hasSmsPermission'] as bool? ?? false,
    hasDndAccess: map['hasDndAccess'] as bool? ?? false,
  );

  ProtectionMode get mode {
    if (screeningSupported && hasScreeningRole) return ProtectionMode.screening;
    if (hasPhonePermissions && hasDndAccess) return ProtectionMode.ringer;
    return ProtectionMode.none;
  }

  /// The fallback is only worth offering when screening isn't already handling it.
  bool get needsFallbackSetup =>
      mode != ProtectionMode.screening &&
      (!hasPhonePermissions || !hasDndAccess);

  /// Declining a call needs the screening API; the ringer path cannot do it.
  bool get canDeclineCalls => mode == ProtectionMode.screening;
}
