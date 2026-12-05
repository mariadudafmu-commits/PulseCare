/// Sleep quality options matching the PulseCare daily check-in scale.
enum SleepQuality {
  poor('Ruim'),
  regular('Regular'),
  good('Boa'),
  restorative('Reparadora');

  const SleepQuality(this.label);

  final String label;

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
/// - [sleepHours]: 3.0 .. 10.0 hours
/// - [sleepQuality]: Ruim / Regular / Boa / Reparadora
/// - [stressLevel]: 1 .. 10
class CheckIn {
  const CheckIn({
    required this.id,
    required this.mood,
    required this.sleepHours,
    required this.sleepQuality,
    required this.stressLevel,
    required this.createdAt,
    this.note,
    this.tags = const <String>[],
  });

  final String id;
  final int mood;
  final double sleepHours;
  final SleepQuality sleepQuality;
  final int stressLevel;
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

    return CheckIn(
      id: json['id']?.toString() ?? '',
      mood: parsedMood,
      sleepHours: parsedSleepHours,
      sleepQuality: SleepQuality.fromDynamic(json['sleep_quality']),
      stressLevel: parsedStress,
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
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
    'tags': tags,
    'created_at': createdAt.toIso8601String(),
  };
}
