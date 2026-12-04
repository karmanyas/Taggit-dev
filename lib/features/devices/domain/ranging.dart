import 'dart:math' as math;

/// Distance from Bluetooth signal strength, and the "TAGGIT is 5 m away"
/// detector.
///
/// This file is the reference implementation. The native background monitor
/// (android/app/src/main/kotlin/com/taggit/taggit/monitor/Ranging.kt) is a
/// line-by-line port: same names, same operation order, doubles only. Both
/// are checked against test/fixtures/ranging_golden.json. Change both or
/// neither.
///
/// What RSSI can and can't do: a body, pocket or wall changes the signal by
/// 6-20 dB, the same as a 1.6-4.6x change in distance at an indoor path-loss
/// exponent of 3. After calibration expect about +/-20 % typical error
/// (about +/-1 m at 5 m), not centimetres.

/// Every tunable. Sent as-is to the native monitor so both sides agree.
final class RangingParams {
  const RangingParams({
    this.r = 20,
    this.qRest = 0.5,
    this.qMove = 12,
    this.gateDown = 1.5,
    this.gateUp = 2.5,
    this.tauMotion = 2.5,
    this.motionLow = 0.5,
    this.motionHigh = 1.2,
    this.zClamp = 3,
    this.resetAfter = 15,
    this.gapCap = 30,
    this.gapSmoothing = 0.1,
    this.kappa = 3,
    this.h = 10,
    this.cusumMaxStep = 2,
    this.fireMargin = 0.5,
    this.armFraction = 0.7,
    this.armHold = 3,
    this.armSamples = 2,
    this.rearmMeters = 2,
    this.rearmFraction = 0.4,
    this.rearmHold = 5,
    this.rearmSamples = 3,
    this.hintFraction = 0.6,
    this.lostGapFactor = 5,
    this.lostMin = 6,
    this.lostMax = 30,
    this.lostAfterScanStart = 6,
    this.cooldown = 120,
  });

  factory RangingParams.fromJson(Map<String, Object?> json) {
    const s = RangingParams.standard;
    double d(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    int i(String key, int fallback) => (json[key] as num?)?.toInt() ?? fallback;
    return RangingParams(
      r: d('r', s.r),
      qRest: d('qRest', s.qRest),
      qMove: d('qMove', s.qMove),
      gateDown: d('gateDown', s.gateDown),
      gateUp: d('gateUp', s.gateUp),
      tauMotion: d('tauMotion', s.tauMotion),
      motionLow: d('motionLow', s.motionLow),
      motionHigh: d('motionHigh', s.motionHigh),
      zClamp: d('zClamp', s.zClamp),
      resetAfter: d('resetAfter', s.resetAfter),
      gapCap: d('gapCap', s.gapCap),
      gapSmoothing: d('gapSmoothing', s.gapSmoothing),
      kappa: d('kappa', s.kappa),
      h: d('h', s.h),
      cusumMaxStep: d('cusumMaxStep', s.cusumMaxStep),
      fireMargin: d('fireMargin', s.fireMargin),
      armFraction: d('armFraction', s.armFraction),
      armHold: d('armHold', s.armHold),
      armSamples: i('armSamples', s.armSamples),
      rearmMeters: d('rearmMeters', s.rearmMeters),
      rearmFraction: d('rearmFraction', s.rearmFraction),
      rearmHold: d('rearmHold', s.rearmHold),
      rearmSamples: i('rearmSamples', s.rearmSamples),
      hintFraction: d('hintFraction', s.hintFraction),
      lostGapFactor: d('lostGapFactor', s.lostGapFactor),
      lostMin: d('lostMin', s.lostMin),
      lostMax: d('lostMax', s.lostMax),
      lostAfterScanStart: d('lostAfterScanStart', s.lostAfterScanStart),
      cooldown: d('cooldown', s.cooldown),
    );
  }

  static const standard = RangingParams();

  // --- Filter: random-walk Kalman in dB whose process noise follows motion.
  /// Measurement noise, dB^2 (per-packet fading and channel offsets).
  final double r;

  /// Process noise while still / while moving, dB^2/s.
  final double qRest;
  final double qMove;

  /// Huber gate, in standard deviations, for readings below / above the
  /// prediction. Tighter below: fading mostly weakens the signal.
  final double gateDown;
  final double gateUp;

  /// Motion statistic: time constant (s), the |m| range over which the
  /// process noise blends from [qRest] to [qMove], and the clamp on each
  /// normalised innovation.
  final double tauMotion;
  final double motionLow;
  final double motionHigh;
  final double zClamp;

  /// Start over after this long without a reading, s.
  final double resetAfter;

  /// Gaps longer than this don't move the typical-gap estimate further, s.
  final double gapCap;
  final double gapSmoothing;

  // --- Separation detector.
  /// CUSUM allowance, dB, and decision level, dB*s.
  final double kappa;
  final double h;

  /// Longest time step counted per reading, s.
  final double cusumMaxStep;

  /// The alert level sits this far below the expected RSSI at the alert
  /// distance, dB.
  final double fireMargin;

  /// First armed once within this fraction of the alert distance, held for
  /// [armHold] s and [armSamples] readings.
  final double armFraction;
  final double armHold;
  final int armSamples;

  /// After an alert, re-armed (and the alert cleared) only once back within
  /// min([rearmMeters], [rearmFraction] * distance), held for [rearmHold] s
  /// and [rearmSamples] readings.
  final double rearmMeters;
  final double rearmFraction;
  final double rearmHold;
  final int rearmSamples;

  /// "Heading away" below this fraction of the alert distance (filtered
  /// value only: one faded packet doesn't count).
  final double hintFraction;

  /// Silence of this many typical gaps, clamped to [lostMin, lostMax] s,
  /// while heading away counts as having walked out of range.
  final double lostGapFactor;
  final double lostMin;
  final double lostMax;

  /// No lost-signal alert this soon after a scan (re)start, s.
  final double lostAfterScanStart;

  /// At most one alert per tag in this many seconds.
  final double cooldown;

  Map<String, Object> toJson() => {
    'r': r,
    'qRest': qRest,
    'qMove': qMove,
    'gateDown': gateDown,
    'gateUp': gateUp,
    'tauMotion': tauMotion,
    'motionLow': motionLow,
    'motionHigh': motionHigh,
    'zClamp': zClamp,
    'resetAfter': resetAfter,
    'gapCap': gapCap,
    'gapSmoothing': gapSmoothing,
    'kappa': kappa,
    'h': h,
    'cusumMaxStep': cusumMaxStep,
    'fireMargin': fireMargin,
    'armFraction': armFraction,
    'armHold': armHold,
    'armSamples': armSamples,
    'rearmMeters': rearmMeters,
    'rearmFraction': rearmFraction,
    'rearmHold': rearmHold,
    'rearmSamples': rearmSamples,
    'hintFraction': hintFraction,
    'lostGapFactor': lostGapFactor,
    'lostMin': lostMin,
    'lostMax': lostMax,
    'lostAfterScanStart': lostAfterScanStart,
    'cooldown': cooldown,
  };
}

/// Random-walk Kalman filter over RSSI in dB. Its process noise follows
/// motion (calm while you stand still, quick while you walk), and outliers
/// get bounded influence, more tightly for drops. Time is in seconds.
final class RangeFilter {
  RangeFilter([this.params = RangingParams.standard]);

  final RangingParams params;

  double? _x;
  double _p = 0;
  double _m = 0;
  double _tLast = 0;
  double? _gap;
  int _n = 0;

  /// Filtered RSSI, dBm; null before the first reading.
  double? get x => _x;

  /// Variance of [x], dB^2.
  double get p => _p;

  /// Motion statistic: a smoothed normalised innovation, about 0 at rest.
  double get m => _m;

  /// Typical time between readings, s; null until there are two. Kept
  /// across restarts: it describes the phone's scanning, not the tag.
  double? get gap => _gap;

  /// Readings since the last (re)start.
  int get n => _n;

  /// Time of the latest reading, s.
  double get tLast => _tLast;

  void add(double t, double z) {
    final p = params;
    final x0 = _x;
    if (x0 == null || t - _tLast > p.resetAfter) {
      _x = z;
      _p = p.r;
      _m = 0;
      _tLast = x0 == null ? t : math.max(_tLast, t);
      _n = 1;
      return;
    }
    // Out-of-order or duplicate times never move the clock backwards.
    final dt = math.max(t - _tLast, 0.0);
    final g1 = math.min(dt, p.gapCap);
    final gap0 = _gap;
    _gap = gap0 == null ? g1 : gap0 + p.gapSmoothing * (g1 - gap0);
    _tLast = math.max(_tLast, t);

    final u = ((_m.abs() - p.motionLow) / (p.motionHigh - p.motionLow))
        .clamp(0.0, 1.0)
        .toDouble();
    final q = p.qRest + (p.qMove - p.qRest) * u;
    final pp = _p + q * dt;
    final nu = z - x0;
    final zeta = nu / math.sqrt(pp + p.r);
    final c = zeta < 0 ? p.gateDown : p.gateUp;
    final rEff = zeta.abs() <= c ? p.r : p.r * zeta.abs() / c;
    final k = pp / (pp + rEff);
    _x = x0 + k * nu;
    _p = (1 - k) * pp;
    final a = 1 - math.exp(-dt / p.tauMotion);
    _m = (1 - a) * _m + a * zeta.clamp(-p.zClamp, p.zClamp);
    _n += 1;
  }

  /// Forgets everything but the typical gap.
  void reset() {
    _x = null;
    _p = 0;
    _m = 0;
    _n = 0;
  }
}

/// Log-distance path loss with a posture term:
/// RSSI(d) = A - 10 * n * log10(d) - L * w(d), where w rises smoothly from 0
/// at 1.5 m (you face the tag up close) to 1 at 4 m (it is behind you, as
/// when walking away).
final class RangeModel {
  const RangeModel({
    required this.rssiAt1m,
    required this.exponent,
    this.bodyLoss = 0,
  });

  /// Indoor default: the user's own data implied about 3.1; homes and
  /// offices measure 2.8-3.0.
  static const defaultExponent = 3.0;

  /// When neither this phone's calibration nor the tag's own figure is known.
  static const defaultRssiAt1m = -59.0;

  static const minMeters = 0.1;
  static const maxMeters = 30.0;
  static const postureFrom = 1.5;
  static const postureTo = 4.0;

  final double rssiAt1m;
  final double exponent;

  /// Extra loss, dB, with your body between phone and tag.
  final double bodyLoss;

  double _posture(double meters) {
    if (bodyLoss <= 0) return 0;
    final s =
        (math.log(meters / postureFrom) / math.log(postureTo / postureFrom))
            .clamp(0.0, 1.0)
            .toDouble();
    return s * s * (3 - 2 * s);
  }

  double rssiAt(double meters) =>
      rssiAt1m -
      10 * exponent * (math.log(meters) / math.ln10) -
      bodyLoss * _posture(meters);

  double metersAt(double rssi) {
    if (bodyLoss <= 0) {
      final d = math.pow(10, (rssiAt1m - rssi) / (10 * exponent)).toDouble();
      return d.clamp(minMeters, maxMeters).toDouble();
    }
    if (rssi >= rssiAt(minMeters)) return minMeters;
    if (rssi <= rssiAt(maxMeters)) return maxMeters;
    var lo = math.log(minMeters);
    var hi = math.log(maxMeters);
    for (var i = 0; i < 48; i++) {
      final mid = (lo + hi) / 2;
      if (rssiAt(math.exp(mid)) > rssi) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return math.exp((lo + hi) / 2);
  }

  /// The same model with a different body loss.
  RangeModel withBodyLoss(double loss) =>
      RangeModel(rssiAt1m: rssiAt1m, exponent: exponent, bodyLoss: loss);

  @override
  bool operator ==(Object other) =>
      other is RangeModel &&
      other.rssiAt1m == rssiAt1m &&
      other.exponent == exponent &&
      other.bodyLoss == bodyLoss;

  @override
  int get hashCode => Object.hash(rssiAt1m, exponent, bodyLoss);

  @override
  String toString() => 'RangeModel($rssiAt1m dBm, n=$exponent, L=$bodyLoss)';
}

enum CalibrationMethod {
  /// 1 m, 5 m facing and 5 m back turned: A, n and body loss.
  full,

  /// 1 m and 5 m facing: A and n.
  twoPoint,

  /// 1 m only: A, with the default exponent.
  onePoint,

  /// From an older version: a 1 m median, with the default exponent.
  legacy,
}

/// What this phone measured for one TAGGIT. Kept on the phone only: it
/// describes the phone's antenna and the home as much as the tag.
final class TagCalibration {
  const TagCalibration({
    required this.rssiAt1m,
    required this.exponent,
    required this.method,
    this.bodyLoss = 0,
    this.rssiAt5mFacing,
    this.rssiAt5mBack,
    this.weakBack = false,
    this.measuredAt,
  });

  factory TagCalibration.fromJson(Map<String, Object?> json) => TagCalibration(
    rssiAt1m: (json['rssiAt1m']! as num).toDouble(),
    exponent:
        (json['exponent'] as num?)?.toDouble() ?? RangeModel.defaultExponent,
    method:
        CalibrationMethod.values.asNameMap()[json['method']] ??
        CalibrationMethod.legacy,
    bodyLoss: (json['bodyLoss'] as num?)?.toDouble() ?? 0,
    rssiAt5mFacing: (json['rssiAt5mFacing'] as num?)?.toDouble(),
    rssiAt5mBack: (json['rssiAt5mBack'] as num?)?.toDouble(),
    weakBack: json['weakBack'] == true,
    measuredAt: switch (json['measuredAt']) {
      final String s => DateTime.tryParse(s),
      _ => null,
    },
  );

  /// A 1 m figure from an older version of the app.
  factory TagCalibration.legacy(double rssiAt1m) => TagCalibration(
    rssiAt1m: rssiAt1m,
    exponent: RangeModel.defaultExponent,
    method: CalibrationMethod.legacy,
  );

  final double rssiAt1m;
  final double exponent;
  final CalibrationMethod method;
  final double bodyLoss;
  final double? rssiAt5mFacing;
  final double? rssiAt5mBack;

  /// The back-turned 5 m station heard too little; the body loss is a
  /// conservative estimate and the alert leans on the lost-signal rule.
  final bool weakBack;
  final DateTime? measuredAt;

  /// For the alert: the full body loss (walking away, tag behind you).
  RangeModel get alertModel =>
      RangeModel(rssiAt1m: rssiAt1m, exponent: exponent, bodyLoss: bodyLoss);

  /// For the screen: half the body loss, an averaged posture.
  RangeModel get displayModel => alertModel.withBodyLoss(bodyLoss / 2);

  Map<String, Object> toJson() => {
    'rssiAt1m': rssiAt1m,
    'exponent': exponent,
    'method': method.name,
    'bodyLoss': bodyLoss,
    'rssiAt5mFacing': ?rssiAt5mFacing,
    'rssiAt5mBack': ?rssiAt5mBack,
    if (weakBack) 'weakBack': true,
    if (measuredAt case final at?) 'measuredAt': at.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is TagCalibration &&
      other.rssiAt1m == rssiAt1m &&
      other.exponent == exponent &&
      other.method == method &&
      other.bodyLoss == bodyLoss &&
      other.rssiAt5mFacing == rssiAt5mFacing &&
      other.rssiAt5mBack == rssiAt5mBack &&
      other.weakBack == weakBack;

  @override
  int get hashCode => Object.hash(
    rssiAt1m,
    exponent,
    method,
    bodyLoss,
    rssiAt5mFacing,
    rssiAt5mBack,
    weakBack,
  );
}

/// One calibration station's measurement.
final class CalibrationStation {
  const CalibrationStation({
    required this.level,
    required this.samples,
    required this.spread,
  });

  /// The robust (asymmetric Huber) level of the readings, dBm: the statistic
  /// the live filter settles on, so the two can't disagree.
  final double level;
  final int samples;

  /// 1.4826 * median absolute deviation, dB.
  final double spread;
}

/// Something worth telling the user about a calibration.
enum CalibrationWarning {
  /// 1 m to 5 m changed the signal by less than 8 dB.
  barelyChanged,

  /// More than 32 dB: probably not 5 m, or something in the way.
  tooWeakAtFive,

  /// The fitted exponent was outside 1.6-4.5 and was clamped.
  exponentClamped,

  /// The back-turned station heard too little (see [TagCalibration.weakBack]).
  weakBack,
}

abstract final class Calibration {
  /// A station wants this many readings; with fewer than [failBelow] it fails.
  static const wantSamples = 12;
  static const failBelow = 8;
  static const minExponent = 1.6;
  static const maxExponent = 4.5;
  static const maxBodyLoss = 12.0;

  /// Roughly the weakest signal a phone reports, dBm.
  static const phoneFloor = -96.0;

  /// The level of one station from its readings; null with too few.
  static CalibrationStation? station(
    List<int> rssi, {
    RangingParams params = RangingParams.standard,
  }) {
    if (rssi.length < failBelow) return null;
    final values = [for (final r in rssi) r.toDouble()];
    final scale = math.sqrt(params.r);
    final median = _median(values);
    var x = median;
    for (var iteration = 0; iteration < 50; iteration++) {
      var sumW = 0.0;
      var sumWr = 0.0;
      for (final r in values) {
        final z = (r - x) / scale;
        final w = z >= -params.gateDown && z <= params.gateUp
            ? 1.0
            : (z < 0 ? params.gateDown : params.gateUp) / z.abs();
        sumW += w;
        sumWr += w * r;
      }
      final next = sumWr / sumW;
      final done = (next - x).abs() < 1e-6;
      x = next;
      if (done) break;
    }
    final mad = _median([for (final r in values) (r - median).abs()]);
    return CalibrationStation(
      level: x,
      samples: rssi.length,
      spread: 1.4826 * mad,
    );
  }

  /// The calibration from up to three stations; [oneMetre] is required.
  /// [backTooWeak]: the back-turned station heard fewer than [failBelow]
  /// readings.
  static (TagCalibration, Set<CalibrationWarning>) fit({
    required CalibrationStation oneMetre,
    CalibrationStation? fiveFacing,
    CalibrationStation? fiveBack,
    bool backTooWeak = false,
    DateTime? measuredAt,
  }) {
    final warnings = <CalibrationWarning>{};
    final a = oneMetre.level;
    if (fiveFacing == null) {
      return (
        TagCalibration(
          rssiAt1m: a,
          exponent: RangeModel.defaultExponent,
          method: CalibrationMethod.onePoint,
          measuredAt: measuredAt,
        ),
        warnings,
      );
    }
    final drop = a - fiveFacing.level;
    if (drop < 8) warnings.add(CalibrationWarning.barelyChanged);
    if (drop > 32) warnings.add(CalibrationWarning.tooWeakAtFive);
    final raw = drop / (10 * math.log(5) / math.ln10);
    final n = raw.clamp(minExponent, maxExponent).toDouble();
    if (n != raw) warnings.add(CalibrationWarning.exponentClamped);

    var loss = 0.0;
    var weak = false;
    if (backTooWeak) {
      // Barely heard with the back turned: it was near the phone's floor.
      loss = (fiveFacing.level - phoneFloor).clamp(0.0, maxBodyLoss);
      weak = true;
      warnings.add(CalibrationWarning.weakBack);
    } else if (fiveBack != null) {
      loss = (fiveFacing.level - fiveBack.level).clamp(0.0, maxBodyLoss);
      if (loss < 1) loss = 0;
    }
    final full = fiveBack != null || backTooWeak;
    return (
      TagCalibration(
        rssiAt1m: a,
        exponent: n,
        method: full ? CalibrationMethod.full : CalibrationMethod.twoPoint,
        bodyLoss: loss,
        rssiAt5mFacing: fiveFacing.level,
        rssiAt5mBack: fiveBack?.level,
        weakBack: weak,
        measuredAt: measuredAt,
      ),
      warnings,
    );
  }

  static double _median(List<double> values) {
    final sorted = [...values]..sort();
    final m = sorted.length ~/ 2;
    return sorted.length.isOdd ? sorted[m] : (sorted[m - 1] + sorted[m]) / 2;
  }
}

enum SeparationState { disarmed, armed, alerted }

enum SeparationEvent {
  /// Seen near: from now on it can alert.
  armed,

  /// Back near after an alert: clear the notification.
  rearmed,

  /// The filtered signal stayed below the alert level long enough.
  alertDistance,

  /// It went silent while heading away: walked out of range.
  alertLost,
}

/// Decides when a tag has become "about [meters] away", per tag. A tag must
/// first be seen near, so one left at home never alerts when monitoring
/// starts. Times are seconds on one monotonic clock.
final class SeparationDetector {
  SeparationDetector({
    required RangeModel model,
    required double meters,
    this.params = RangingParams.standard,
  }) {
    setModel(model, meters);
  }

  final RangingParams params;

  SeparationState state = SeparationState.disarmed;

  /// Thresholds, dBm: alert below [tFire]; first armed at or above [tArm];
  /// re-armed at or above [tRearm]; "heading away" below [tHint].
  late double tFire;
  late double tArm;
  late double tRearm;
  late double tHint;

  /// CUSUM, dB*s.
  double s = 0;
  double? tPrev;
  double? xLast;
  double? nearSince;
  int nearCount = 0;
  double lastAlertAt = double.negativeInfinity;
  bool suspended = false;

  /// An alert was raised and hasn't been cleared by coming back near, even
  /// across [resume].
  bool alertOutstanding = false;

  /// New calibration or alert distance: keeps the state (and any alert
  /// showing), restarts only the evidence.
  void setModel(RangeModel model, double meters) {
    final p = params;
    tFire = model.rssiAt(meters) - p.fireMargin;
    tArm = model.rssiAt(meters * p.armFraction);
    tRearm = model.rssiAt(math.min(p.rearmMeters, meters * p.rearmFraction));
    tHint = model.rssiAt(meters * p.hintFraction);
    s = 0;
  }

  /// A reading at [t] whose filtered value is [x]. Returns the event it
  /// caused, if any.
  SeparationEvent? onSample(double t, double x) {
    final p = params;
    final prev = tPrev;
    final dtc = prev == null
        ? 0.0
        : (t - prev).clamp(0.0, p.cusumMaxStep).toDouble();
    tPrev = prev == null ? t : math.max(prev, t);
    xLast = x;
    if (suspended) return null;

    final alerted = state == SeparationState.alerted;
    final nearLevel = alerted ? tRearm : tArm;
    final hold = alerted ? p.rearmHold : p.armHold;
    final need = alerted ? p.rearmSamples : p.armSamples;
    if (x >= nearLevel) {
      s = 0;
      final since = nearSince ??= t;
      nearCount += 1;
      if (state != SeparationState.armed &&
          t - since >= hold &&
          nearCount >= need) {
        state = SeparationState.armed;
        nearSince = null;
        nearCount = 0;
        if (alertOutstanding) {
          alertOutstanding = false;
          return SeparationEvent.rearmed;
        }
        return SeparationEvent.armed;
      }
      return null;
    }
    nearSince = null;
    nearCount = 0;
    if (state != SeparationState.armed) return null;
    s = math.max(0.0, s + (tFire - x - p.kappa) * dtc);
    if (s >= p.h && t - lastAlertAt >= p.cooldown) {
      return _alert(t, SeparationEvent.alertDistance);
    }
    return null;
  }

  /// Heading away: the filtered value is below the hint level.
  bool get isFarIsh {
    final x = xLast;
    return x != null && x < tHint;
  }

  /// How long a silence counts as walking out of range, s.
  double lostAfter(double? gap) => (params.lostGapFactor * (gap ?? 1.0))
      .clamp(params.lostMin, params.lostMax)
      .toDouble();

  /// When to run [onTick] next, or null if no lost-signal alert can come
  /// from silence alone.
  double? lostDeadline(double? gap, double scanStartedAt) {
    final prev = tPrev;
    if (state != SeparationState.armed ||
        suspended ||
        prev == null ||
        !isFarIsh) {
      return null;
    }
    return math.max(
      math.max(prev + lostAfter(gap), scanStartedAt + params.lostAfterScanStart),
      lastAlertAt + params.cooldown,
    );
  }

  /// The lost-signal check at [now]; [scanStartedAt] is the latest scan
  /// (re)start on the same clock.
  SeparationEvent? onTick(double now, double? gap, double scanStartedAt) {
    final prev = tPrev;
    if (state == SeparationState.armed &&
        !suspended &&
        prev != null &&
        isFarIsh &&
        now - prev >= lostAfter(gap) &&
        now - scanStartedAt >= params.lostAfterScanStart &&
        now - lastAlertAt >= params.cooldown) {
      return _alert(now, SeparationEvent.alertLost);
    }
    return null;
  }

  SeparationEvent _alert(double t, SeparationEvent event) {
    state = SeparationState.alerted;
    s = 0;
    lastAlertAt = t;
    alertOutstanding = true;
    nearSince = null;
    nearCount = 0;
    return event;
  }

  /// Our own connection, a calibration, a pause, Bluetooth or location off:
  /// nothing heard means nothing.
  void suspend() => suspended = true;

  /// Starts over: must be seen near again before it can alert. An alert
  /// still showing stays until the tag is back within the re-arm distance.
  void resume() {
    suspended = false;
    s = 0;
    nearSince = null;
    nearCount = 0;
    xLast = null;
    state = alertOutstanding
        ? SeparationState.alerted
        : SeparationState.disarmed;
  }
}
