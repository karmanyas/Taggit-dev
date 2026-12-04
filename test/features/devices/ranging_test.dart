import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:taggit/features/devices/domain/ranging.dart';

/// Deterministic "fading": a fixed table, no RNG.
const _noise = [0, 2, -1, 3, -2, 1, -3, 0, 2, -1, 1, -2, 4, -4, 0, 1];

void main() {
  const model = RangeModel(rssiAt1m: -65, exponent: 3);

  group('RangeFilter', () {
    test('the first reading initialises it', () {
      final f = RangeFilter()..add(0, -70);
      expect(f.x, -70);
      expect(f.v, 0);
      expect(f.p11, 25);
      expect(f.n, 1);
      expect(f.gap, isNull);
    });

    test('a steady signal settles on its level', () {
      final f = RangeFilter();
      for (var i = 0; i < 60; i++) {
        f.add(i.toDouble(), -70);
      }
      expect(f.x, closeTo(-70, 0.05));
      expect(f.v.abs(), lessThan(0.05));
      expect(f.gap, closeTo(1, 1e-9));
    });

    test('follows a step within a few seconds at 1 reading/s', () {
      final f = RangeFilter();
      for (var i = 0; i < 20; i++) {
        f.add(i.toDouble(), -65);
      }
      var reached90 = double.infinity;
      for (var i = 20; i < 40; i++) {
        f.add(i.toDouble(), -80);
        if (f.x! <= -78.5 && reached90.isInfinite) reached90 = i - 19.0;
      }
      expect(reached90, lessThanOrEqualTo(6));
    });

    test('tracks someone walking away (-3 dB/s) closely', () {
      final f = RangeFilter();
      for (var i = 0; i < 10; i++) {
        f.add(i.toDouble(), -65);
      }
      double truth = -65;
      for (var i = 10; i < 20; i++) {
        truth -= 3;
        f.add(i.toDouble(), truth);
      }
      expect((f.x! - truth).abs(), lessThan(2));
    });

    test('one deep fade barely moves it', () {
      final f = RangeFilter();
      for (var i = 0; i < 30; i++) {
        f.add(i.toDouble(), -70);
      }
      f.add(30, -95);
      expect((f.x! + 70).abs(), lessThan(3));
    });

    test('a long silence starts it over', () {
      final f = RangeFilter();
      for (var i = 0; i < 10; i++) {
        f.add(i.toDouble(), -70);
      }
      f.add(9 + 31, -85);
      expect(f.x, -85);
      expect(f.n, 1);
    });

    test('out-of-order and duplicate times never move its clock back', () {
      final f = RangeFilter()
        ..add(10, -70)
        ..add(11, -71)
        ..add(10.5, -70)
        ..add(10.5, -70);
      expect(f.tLast, 11);
      expect(f.x, isNotNull);
      expect(f.gap! >= 0, isTrue);
    });

    test('stays sane on noisy input: bounded rate, positive variances', () {
      final f = RangeFilter();
      for (var i = 0; i < 300; i++) {
        f.add(i * 0.7, -75.0 + _noise[i % _noise.length] * 3);
        expect(f.v.abs(), lessThanOrEqualTo(8));
        expect(f.p11, greaterThan(0));
        expect(f.p22, greaterThan(0));
      }
    });

    test('settles in about the same time at 1 and 5 readings/s', () {
      double settle(double every) {
        final f = RangeFilter();
        for (var t = 0.0; t < 20; t += every) {
          f.add(t, -65);
        }
        for (var t = 20.0; t < 40; t += every) {
          f.add(t, -80);
          if (f.x! <= -78.5) return t - 20;
        }
        return double.infinity;
      }

      final slow = settle(1);
      final fast = settle(0.2);
      expect(fast, lessThanOrEqualTo(slow));
      expect(fast, greaterThan(slow * 0.3));
    });
  });

  group('RangeModel', () {
    test('-65 dBm at 1 m and exponent 3: 5 m is -85.97 dBm', () {
      expect(model.rssiAt(5), closeTo(-85.9691, 1e-4));
      expect(model.metersAt(-85.9691), closeTo(5, 1e-4));
      expect(model.metersAt(model.rssiAt(3.7)), closeTo(3.7, 1e-9));
    });

    test('the user\'s case: a 20.4 dB drop is 4.8 m at n=3, not 10.5 m', () {
      expect(model.metersAt(-65 - 20.4), closeTo(4.79, 0.01));
      const old = RangeModel(rssiAt1m: -65, exponent: 2);
      expect(old.metersAt(-65 - 20.4), closeTo(10.47, 0.01));
    });

    test('clamps to 0.1-30 m', () {
      expect(model.metersAt(-20), 0.1);
      expect(model.metersAt(-140), 30);
    });
  });

  group('Calibration', () {
    test('the level is the mean of the filter after a 25 % burn-in', () {
      final readings = [
        for (var i = 0; i < 20; i++)
          (i.toDouble(), -70 + _noise[i % _noise.length]),
      ];
      final level = Calibration.level(readings)!;
      final f = RangeFilter();
      final outs = <double>[];
      for (final (t, z) in readings) {
        f.add(t, z.toDouble());
        outs.add(f.x!);
      }
      final kept = outs.sublist(5);
      expect(level.level, closeTo(kept.reduce((a, b) => a + b) / 15, 1e-12));
      expect(level.samples, 20);
      expect(level.spread, closeTo(1.4826 * 1.5, 1e-9));
    });

    test('rejects too few or unsteady readings', () {
      expect(Calibration.checkStep(null), CalibrationProblem.tooFewSamples);
      final few = Calibration.level([
        for (var i = 0; i < 8; i++) (i.toDouble(), -70),
      ]);
      expect(Calibration.checkStep(few), CalibrationProblem.tooFewSamples);
      final wild = Calibration.level([
        for (var i = 0; i < 20; i++) (i.toDouble(), i.isEven ? -60 : -85),
      ]);
      expect(Calibration.checkStep(wild), CalibrationProblem.tooUnsteady);
    });

    test('two points give the exponent, within sane bounds', () {
      expect(Calibration.exponentFrom(-65, -85.9691), closeTo(3, 1e-4));
      expect(Calibration.checkExponent(3.1), isNull);
      expect(
        Calibration.checkExponent(1.2),
        CalibrationProblem.fiveMetresTooStrong,
      );
      expect(
        Calibration.checkExponent(5),
        CalibrationProblem.fiveMetresTooWeak,
      );
    });

    test('TagCalibration round-trips through JSON', () {
      final c = TagCalibration(
        rssiAt1m: -66.2,
        exponent: 3.12,
        method: CalibrationMethod.twoPoint,
        rssiAt5m: -88,
        measuredAt: DateTime.utc(2026, 12, 4, 14),
      );
      final back = TagCalibration.fromJson(c.toJson());
      expect(back, c);
      expect(back.measuredAt, DateTime.utc(2026, 12, 4, 14));
    });
  });

  group('SeparationDetector', () {
    late SeparationDetector d;

    setUp(() => d = SeparationDetector(model: model, meters: 5));

    /// Feeds readings where the filtered value equals the raw one.
    SeparationEvent? feed(double t, double x) => d.onSample(t, x, x);

    void arm({double from = 0}) {
      for (var i = 0; i <= 3; i++) {
        feed(from + i, -66);
      }
    }

    test('arms only after 3 s and 2 readings near', () {
      expect(feed(0, -66), isNull);
      expect(feed(1, -66), isNull);
      expect(feed(2, -66), isNull);
      expect(feed(3, -66), SeparationEvent.armed);
      expect(d.state, SeparationState.armed);
    });

    test('a tag never seen near never alerts', () {
      for (var i = 0; i < 60; i++) {
        expect(feed(i.toDouble(), d.tFire - 10), isNull);
      }
      expect(d.state, SeparationState.disarmed);
    });

    test('far below the alert level: fires on the 4th reading', () {
      arm();
      final far = d.tFire - 6; // 3 dB*s of evidence per reading
      expect(feed(4, far), isNull); // dt 1: 3
      expect(feed(5, far), isNull); // 6
      expect(feed(6, far), isNull); // 9
      expect(feed(7, far), SeparationEvent.alertDistance); // 12
      expect(d.state, SeparationState.alerted);
    });

    test('hovering just past the alert level never fires', () {
      arm();
      for (var i = 4; i < 200; i++) {
        expect(feed(i.toDouble(), d.tFire - 2.9), isNull);
      }
    });

    test('back near clears the alert; another needs the cooldown', () {
      arm();
      for (var i = 4; i <= 7; i++) {
        feed(i.toDouble(), d.tFire - 6);
      }
      expect(d.state, SeparationState.alerted);
      var rearmed = false;
      for (var i = 8; i <= 11; i++) {
        rearmed = rearmed || feed(i.toDouble(), -66) == SeparationEvent.rearmed;
      }
      expect(rearmed, isTrue);
      for (var i = 12; i <= 30; i++) {
        expect(feed(i.toDouble(), d.tFire - 6), isNull, reason: 'cooldown');
      }
      SeparationEvent? later;
      for (var i = 31; i <= 80 && later == null; i++) {
        later = feed(i.toDouble(), d.tFire - 6);
      }
      expect(later, SeparationEvent.alertDistance);
    });

    test('going silent while heading away fires the lost alert', () {
      arm();
      feed(4, d.tHint - 1);
      expect(d.isFarIsh, isTrue);
      expect(d.lostDeadline(1), 4 + 5);
      expect(d.onTick(8.9, 1, 0), isNull);
      expect(d.onTick(9, 1, 0), SeparationEvent.alertLost);
    });

    test('the lost wait scales with the reading rate, 4-30 s', () {
      expect(d.lostAfter(0.5), 4);
      expect(d.lostAfter(2), 10);
      expect(d.lostAfter(20), 30);
      expect(d.lostAfter(null), 5);
    });

    test('no lost alert when near, nor right after a scan restart', () {
      arm();
      feed(4, -66);
      expect(d.lostDeadline(1), isNull);
      expect(d.onTick(20, 1, 0), isNull);

      feed(21, d.tHint - 1);
      expect(d.onTick(26, 1, 22), isNull, reason: 'scan restarted at 22');
      expect(d.onTick(28, 1, 22), SeparationEvent.alertLost);
    });

    test('one faded packet is not "heading away"; two are', () {
      arm();
      d.onSample(4, d.tFire - 10, -70);
      expect(d.isFarIsh, isFalse);
      d.onSample(5, d.tFire - 10, -70);
      expect(d.isFarIsh, isTrue);
    });

    test('suspended: no alerts; resume needs it near again, then clears', () {
      arm();
      for (var i = 4; i <= 7; i++) {
        feed(i.toDouble(), d.tFire - 6);
      }
      expect(d.alertOutstanding, isTrue);
      d.suspend();
      for (var i = 8; i < 20; i++) {
        expect(feed(i.toDouble(), d.tFire - 20), isNull);
      }
      d.resume();
      expect(d.state, SeparationState.disarmed);
      SeparationEvent? event;
      for (var i = 100; i <= 103; i++) {
        event = feed(i.toDouble(), -66) ?? event;
      }
      expect(event, SeparationEvent.rearmed, reason: 'the old alert clears');
    });

    test('a new calibration keeps the state and restarts the evidence', () {
      arm();
      feed(4, d.tFire - 6);
      expect(d.s, greaterThan(0));
      d.setModel(const RangeModel(rssiAt1m: -68, exponent: 3.2), 5);
      expect(d.state, SeparationState.armed);
      expect(d.s, 0);
      expect(d.tFire, closeTo(-68 - 10 * 3.2 * math.log(5) / math.ln10, 1e-9));
    });
  });
}
