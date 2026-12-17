/// What the app saves about a person: their profile and what happened since they quit.
/// The JSON is exactly the web app's (localStorage 'nafas.v1'), so old data and old
/// backup files keep working.
library;

/// Writes a whole number without ".0", as JavaScript did.
Object jsonNum(double v) => v == v.truncateToDouble() && v.abs() < 9e15 ? v.toInt() : v;

/// A finite number, like core.js's `num`.
bool isNum(Object? v) => v is num && v.isFinite;

class Goal {
  const Goal({required this.name, required this.price});
  final String name;
  final double price;

  Map<String, Object?> toJson() => {'name': name, 'price': jsonNum(price)};
}

class Profile {
  const Profile({
    required this.quitAt,
    required this.perDay,
    required this.perPack,
    required this.packPrice,
    required this.currency,
    this.lang,
    this.reasons = const [],
    required this.updatedAt,
    this.seen = const [],
    this.goal,
  });

  /// When they quit (or will quit), in milliseconds since 1970.
  final int quitAt;
  final double perDay, perPack, packPrice;
  final String currency;

  /// The app's language when chosen by hand, else null (then the phone's language decides).
  final String? lang;
  final List<String> reasons;
  final int updatedAt;

  /// Milestones and badges already celebrated.
  final List<String> seen;
  final Goal? goal;

  /// Builds a profile from JSON that validateProfile accepted.
  factory Profile.fromJson(Map<String, Object?> j) => Profile(
        quitAt: (j['quitAt'] as num).toInt(),
        perDay: (j['perDay'] as num).toDouble(),
        perPack: (j['perPack'] as num).toDouble(),
        packPrice: (j['packPrice'] as num).toDouble(),
        currency: j['currency'] as String,
        lang: j['lang'] as String?,
        reasons: [for (final r in (j['reasons'] as List? ?? const [])) r as String],
        updatedAt: (j['updatedAt'] as num).toInt(),
        seen: [for (final s in (j['seen'] as List? ?? const [])) s as String],
        goal: j['goal'] is Map
            ? Goal(
                name: (j['goal'] as Map)['name'] as String,
                price: ((j['goal'] as Map)['price'] as num).toDouble())
            : null,
      );

  Map<String, Object?> toJson() => {
        'quitAt': quitAt,
        'perDay': jsonNum(perDay),
        'perPack': jsonNum(perPack),
        'packPrice': jsonNum(packPrice),
        'currency': currency,
        if (lang != null) 'lang': lang,
        'reasons': reasons,
        'updatedAt': updatedAt,
        'seen': seen,
        'goal': goal?.toJson(),
      };

  Profile copyWith({
    int? quitAt,
    double? perDay,
    double? perPack,
    double? packPrice,
    String? currency,
    String? Function()? lang,
    List<String>? reasons,
    int? updatedAt,
    List<String>? seen,
    Goal? Function()? goal,
  }) =>
      Profile(
        quitAt: quitAt ?? this.quitAt,
        perDay: perDay ?? this.perDay,
        perPack: perPack ?? this.perPack,
        packPrice: packPrice ?? this.packPrice,
        currency: currency ?? this.currency,
        lang: lang != null ? lang() : this.lang,
        reasons: reasons ?? this.reasons,
        updatedAt: updatedAt ?? this.updatedAt,
        seen: seen ?? this.seen,
        goal: goal != null ? goal() : this.goal,
      );
}

/// Something that happened: a craving beaten, a slip, a restart, the daily pledge, a workout.
class Event {
  const Event({required this.id, required this.type, required this.at, this.count, this.trigger, this.kind});
  final String id;

  /// craving | slip | restart | pledge | move
  final String type;
  final int at;

  /// Cigarettes smoked, for a slip.
  final int? count;

  /// What set off a craving or a slip (core TRIGGERS).
  final String? trigger;

  /// The routine, for a workout (core ROUTINES).
  final String? kind;

  Map<String, Object?> toJson() => {
        'id': id,
        'type': type,
        'at': at,
        if (count != null) 'count': count,
        if (trigger != null) 'trigger': trigger,
        if (kind != null) 'kind': kind,
      };
}
