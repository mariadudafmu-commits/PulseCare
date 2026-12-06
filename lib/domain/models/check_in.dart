/// Sleep quality options matching the PulseCare daily check-in scale.
enum SleepQuality {
  poor('Ruim'),
  regular('Regular'),
  good('Boa'),
  restorative('Reparadora');

  const SleepQuality(this.label);

  final String label;

  /// Returns physiologically realistic sleep quality options for [hours] slept.
  static List<SleepQuality> allowedForHours(double hours) {
    if (hours < 4.5) {
      return const [SleepQuality.poor];
    }
    if (hours < 6.0) {
      return const [SleepQuality.poor, SleepQuality.regular];
    }
    if (hours < 7.0) {
      return const [SleepQuality.poor, SleepQuality.regular, SleepQuality.good];
    }
    if (hours <= 10.5) {
      return SleepQuality.values;
    }
    return const [SleepQuality.poor, SleepQuality.regular, SleepQuality.good];
  }

  /// Clamps [current] to the highest allowed quality when [hours] changes.
  static SleepQuality clampForHours(SleepQuality current, double hours) {
    final allowed = allowedForHours(hours);
    if (allowed.contains(current)) return current;
    return allowed.last;
  }

  /// Short explanation shown below the pills when some options are restricted.
  static String? restrictionHintForHours(double hours) {
    if (hours < 4.5) {
      return 'Com menos de 4,5h de sono, apenas "Ruim" fica disponível.';
    }
    if (hours < 6.0) {
      return 'Abaixo de 6h, "Boa" e "Reparadora" ficam indisponíveis.';
    }
    if (hours < 7.0) {
      return 'Sono reparador exige pelo menos 7h de descanso.';
    }
    if (hours > 10.5) {
      return 'Acima de 10,5h (sono prolongado), "Reparadora" fica indisponível.';
    }
    return null;
  }

  static SleepQuality fromDynamic(Object? raw) {
    if (raw is int) {
      // Backwards compatibility with legacy v1 numeric values (1..5).
      switch (raw) {
        case 1:
          return SleepQuality.poor;
        case 2:
          return SleepQuality.regular;
        case 3:
          return SleepQuality.good;
        default:
          return SleepQuality.restorative;
      }
    }

    final normalized = raw?.toString().trim().toLowerCase() ?? '';
    switch (normalized) {
      case 'ruim':
      case 'poor':
        return SleepQuality.poor;
      case 'regular':
        return SleepQuality.regular;
      case 'reparadora':
      case 'restorative':
        return SleepQuality.restorative;
      default:
        return SleepQuality.good;
    }
  }
}

/// Represents a quick daily emotional check-in (< 2 min).
///
/// Scales:
/// - [mood]: 1 (Esgotado) .. 5 (Ótimo)
/// - [sleepHours]: 3.0 .. 12.0 hours
/// - [sleepQuality]: Ruim / Regular / Boa / Reparadora
/// - [stressLevel]: 1 .. 10
/// - [anxietyLevel]: 1 .. 10
/// - [sleepLogged]: whether sleep was actively reported in this check-in
class CheckIn {
  const CheckIn({
    required this.id,
    required this.mood,
    required this.sleepHours,
    required this.sleepQuality,
    required this.stressLevel,
    required this.createdAt,
    this.anxietyLevel = 3,
    this.sleepLogged = true,
    this.note,
    this.tags = const <String>[],
  });

  final String id;
  final int mood;
  final double sleepHours;
  final SleepQuality sleepQuality;
  final int stressLevel;
  final int anxietyLevel;
  final bool sleepLogged;
  final String? note;
  final List<String> tags;
  final DateTime createdAt;

  String get moodEmoji {
    switch (mood) {
      case 1:
        return '😫';
      case 2:
        return '😕';
      case 3:
        return '😐';
      case 4:
        return '🙂';
      default:
        return '😄';
    }
  }

  String get moodLabel {
    switch (mood) {
      case 1:
        return 'Esgotado';
      case 2:
        return 'Cansado';
      case 3:
        return 'Neutro';
      case 4:
        return 'Bem';
      default:
        return 'Ótimo';
    }
  }

  String get formattedDate {
    final day = createdAt.day.toString().padLeft(2, '0');
    final month = createdAt.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  factory CheckIn.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final parsedTags = rawTags is List
        ? rawTags.map((item) => item.toString()).toList()
        : <String>[];

    final parsedMood = ((json['mood'] as num?)?.toInt() ?? 3).clamp(1, 5);
    final parsedSleepHours = ((json['sleep_hours'] as num?)?.toDouble() ?? 7.0)
        .clamp(0.0, 24.0);
    final parsedStress = ((json['stress_level'] as num?)?.toInt() ?? 5).clamp(
      1,
      10,
    );
    final parsedAnxiety = ((json['anxiety_level'] as num?)?.toInt() ?? 4).clamp(
      1,
      10,
    );
    final parsedSleepLogged = json['sleep_logged'] is bool
        ? json['sleep_logged'] as bool
        : true;

    return CheckIn(
      id: json['id']?.toString() ?? '',
      mood: parsedMood,
      sleepHours: parsedSleepHours,
      sleepQuality: SleepQuality.fromDynamic(json['sleep_quality']),
      stressLevel: parsedStress,
      anxietyLevel: parsedAnxiety,
      sleepLogged: parsedSleepLogged,
      note: json['note'] as String?,
      tags: parsedTags,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'mood': mood,
    'sleep_hours': sleepHours,
    'sleep_quality': sleepQuality.label,
    'stress_level': stressLevel,
    'anxiety_level': anxietyLevel,
    'sleep_logged': sleepLogged,
    'note': note,
    'tags': tags,
    'created_at': createdAt.toIso8601String(),
  };

  Map<String, dynamic> toSupabaseInsert(String userId) => {
    'user_id': userId,
    'mood': mood,
    'sleep_hours': sleepHours,
    'sleep_quality': sleepQuality.label,
    'stress_level': stressLevel,
    'anxiety_level': anxietyLevel,
    'sleep_logged': sleepLogged,
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
    'tags': tags,
    'created_at': createdAt.toIso8601String(),
  };
}
