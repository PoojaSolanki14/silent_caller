import 'package:flutter_test/flutter_test.dart';
import 'package:silent_caller/src/models.dart';

void main() {
  group('SilenceAction', () {
    test('parse maps wire names and falls back to silent', () {
      expect(SilenceAction.parse('silent'), SilenceAction.silent);
      expect(SilenceAction.parse('vibrate'), SilenceAction.vibrate);
      expect(SilenceAction.parse('reject'), SilenceAction.reject);
      expect(SilenceAction.parse(null), SilenceAction.silent);
      expect(SilenceAction.parse('bogus'), SilenceAction.silent);
    });

    test('wire names match the native side', () {
      expect(SilenceAction.values.map((a) => a.wire),
          ['silent', 'vibrate', 'reject']);
    });

    test('reject is labelled Decline', () {
      expect(SilenceAction.reject.label, 'Decline');
    });
  });

  group('SilentRule', () {
    test('digits strips formatting', () {
      const r = SilentRule(name: 'A', number: '+91 (98765) 43-210');
      expect(r.digits, '919876543210');
    });

    test('equality is by digits only', () {
      const a = SilentRule(name: 'A', number: '98765 43210');
      const b = SilentRule(
        name: 'B',
        number: '9876543210',
        action: SilenceAction.reject,
      );
      expect(a, b);
      expect({a, b}.length, 1);
    });

    test('json round trip per action', () {
      for (final action in SilenceAction.values) {
        final r = SilentRule(name: 'N', number: '1234567', action: action);
        final back = SilentRule.fromJson(r.toJson());
        expect(back.action, action);
        expect(back.name, 'N');
        expect(back.number, '1234567');
      }
    });

    test('fromJson tolerates missing fields', () {
      final r = SilentRule.fromJson({});
      expect(r.name, '');
      expect(r.number, '');
      expect(r.action, SilenceAction.silent);
    });

    test('copyWith overrides only given fields', () {
      const r = SilentRule(name: 'A', number: '1');
      final c = r.copyWith(action: SilenceAction.vibrate);
      expect(c.action, SilenceAction.vibrate);
      expect(c.name, 'A');
    });
  });

  group('Schedule', () {
    test('defaults: 22:00 to 07:00 every day, disabled', () {
      const s = Schedule();
      expect(s.enabled, isFalse);
      expect(s.startMinute, 1320);
      expect(s.endMinute, 420);
      expect(s.everyDay, isTrue);
      expect(s.wrapsMidnight, isTrue);
    });

    test('wrapsMidnight false for same-day and equal windows', () {
      expect(const Schedule(startMinute: 540, endMinute: 1020).wrapsMidnight,
          isFalse);
      expect(const Schedule(startMinute: 540, endMinute: 540).wrapsMidnight,
          isFalse);
    });

    test('start/end convert to TimeOfDay', () {
      const s = Schedule(startMinute: 22 * 60 + 30, endMinute: 6 * 60 + 5);
      expect(s.start.hour, 22);
      expect(s.start.minute, 30);
      expect(s.end.hour, 6);
      expect(s.end.minute, 5);
    });

    test('everyDay false when a day is missing', () {
      expect(const Schedule(days: {1, 2, 3, 4, 5}).everyDay, isFalse);
    });

    test('toJson sorts days; fromJson round trips', () {
      const s = Schedule(
        enabled: true,
        startMinute: 60,
        endMinute: 120,
        days: {7, 1, 3},
      );
      final json = s.toJson();
      expect(json['days'], [1, 3, 7]);
      final back = Schedule.fromJson(json);
      expect(back.enabled, isTrue);
      expect(back.startMinute, 60);
      expect(back.endMinute, 120);
      expect(back.days, {1, 3, 7});
    });

    test('fromJson defaults and num handling', () {
      final s = Schedule.fromJson({'startMinute': 60.0});
      expect(s.startMinute, 60);
      expect(s.endMinute, 420);
      expect(s.enabled, isFalse);
      expect(s.days.length, 7);
    });
  });

  group('AppSettings', () {
    test('defaults', () {
      const s = AppSettings();
      expect(s.enabled, isTrue);
      expect(s.silenceUnknown, isFalse);
      expect(s.repeatBypass, isTrue);
      expect(s.repeatWindowMinutes, 3);
      expect(s.notifyOnSilence, isTrue);
      expect(s.autoReplyEnabled, isFalse);
    });

    test('empty json yields defaults', () {
      final s = AppSettings.fromJson({});
      expect(s.toJson(), const AppSettings().toJson());
    });

    test('full round trip including window bounds 1 and 15', () {
      for (final minutes in [1, 15]) {
        final s = AppSettings(
          enabled: false,
          silenceUnknown: true,
          repeatBypass: false,
          repeatWindowMinutes: minutes,
          schedule: const Schedule(enabled: true, days: {2, 4}),
          autoReplyEnabled: true,
          autoReplyMessage: 'Busy',
          notifyOnSilence: false,
        );
        final back = AppSettings.fromJson(s.toJson());
        expect(back.toJson(), s.toJson());
        expect(back.repeatWindowMinutes, minutes);
        expect(back.schedule.days, {2, 4});
      }
    });

    test('blank auto reply message falls back to default', () {
      final s = AppSettings.fromJson({'autoReplyMessage': '   '});
      expect(s.autoReplyMessage, const AppSettings().autoReplyMessage);
    });

    test('copyWith keeps unspecified fields', () {
      final s = const AppSettings().copyWith(repeatWindowMinutes: 9);
      expect(s.repeatWindowMinutes, 9);
      expect(s.repeatBypass, isTrue);
    });
  });

  group('SilenceEvent', () {
    test('fromJson parses and gapless reflects screening', () {
      final e = SilenceEvent.fromJson({
        'name': 'Bob',
        'number': '123',
        'action': 'reject',
        'method': 'screening',
        'at': 1000,
      });
      expect(e.action, SilenceAction.reject);
      expect(e.gapless, isTrue);
      expect(e.at, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(SilenceEvent.fromJson({'method': 'ringer'}).gapless, isFalse);
    });
  });

  group('NativeStatus', () {
    NativeStatus status({
      bool supported = false,
      bool role = false,
      bool phone = false,
      bool dnd = false,
    }) => NativeStatus.fromMap({
      'screeningSupported': supported,
      'hasScreeningRole': role,
      'hasPhonePermissions': phone,
      'hasDndAccess': dnd,
    });

    test('screening mode needs support and role', () {
      expect(status(supported: true, role: true).mode, ProtectionMode.screening);
      expect(status(supported: true).mode, ProtectionMode.none);
    });

    test('ringer fallback needs phone permission and DND access', () {
      expect(status(phone: true, dnd: true).mode, ProtectionMode.ringer);
      expect(status(phone: true).mode, ProtectionMode.none);
    });

    test('only screening can decline calls', () {
      expect(status(supported: true, role: true).canDeclineCalls, isTrue);
      expect(status(phone: true, dnd: true).canDeclineCalls, isFalse);
    });

    test('needsFallbackSetup', () {
      expect(status(supported: true, role: true).needsFallbackSetup, isFalse);
      expect(status().needsFallbackSetup, isTrue);
      expect(status(phone: true, dnd: true).needsFallbackSetup, isFalse);
    });

    test('unknown is safe', () {
      expect(NativeStatus.unknown.mode, ProtectionMode.none);
    });
  });
}
