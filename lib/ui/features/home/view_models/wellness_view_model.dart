import 'package:flutter/foundation.dart';

import '../../../../core/utils/error_translator.dart';
import '../../../../data/repositories/wellness_repository.dart';
import '../../../../domain/models/ai_insight.dart';
import '../../../../domain/models/behavioral_summary.dart';
import '../../../../domain/models/check_in.dart';
import '../../../../domain/services/behavioral_analyzer.dart';

class WellnessViewModel extends ChangeNotifier {
  WellnessViewModel({required this._repository});

  final WellnessRepository _repository;

  bool _disposed = false;

  bool get isCloudConnected => _repository.isCloudConnected;
  bool get isGeminiEnabled => _repository.isGeminiEnabled;

  List<CheckIn> _checkIns = <CheckIn>[];
  List<CheckIn> get checkIns => List<CheckIn>.unmodifiable(_checkIns);

  AiInsight? _latestInsight;
  AiInsight? get latestInsight => _latestInsight;

  BehavioralSummary get summary => BehavioralAnalyzer.summarize(_checkIns);

  static bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  CheckIn? get todaySleepCheckIn {
    final now = DateTime.now();
    for (final entry in _checkIns) {
      if (entry.sleepLogged && _isSameLocalDay(entry.createdAt, now)) {
        return entry;
      }
    }
    return null;
  }

  bool get hasLoggedSleepToday => todaySleepCheckIn != null;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  String? _feedbackTitle;
  String? get feedbackTitle => _feedbackTitle;

  String? _feedbackMessage;
  String? get feedbackMessage => _feedbackMessage;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> loadInitialData() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      _checkIns = await _repository.getCheckIns();
      _latestInsight = await _repository.getLatestInsight();
      if (_latestInsight == null && _checkIns.isNotEmpty) {
        _latestInsight = BehavioralAnalyzer.buildOfflineInsight(_checkIns);
      }
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<bool> submitCheckIn({
    required int mood,
    required double sleepHours,
    required SleepQuality sleepQuality,
    required int stressLevel,
    required int anxietyLevel,
    String? note,
    List<String> tags = const <String>[],
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final existingSleepToday = todaySleepCheckIn;
      final effectiveSleepLogged = existingSleepToday == null;
      final effectiveSleepHours = existingSleepToday?.sleepHours ?? sleepHours;
      final effectiveSleepQuality =
          existingSleepToday?.sleepQuality ??
          SleepQuality.clampForHours(sleepQuality, sleepHours);

      final result = await _repository.submitCheckIn(
        mood: mood,
        sleepHours: effectiveSleepHours,
        sleepQuality: effectiveSleepQuality,
        stressLevel: stressLevel,
        anxietyLevel: anxietyLevel,
        sleepLogged: effectiveSleepLogged,
        note: note,
        tags: tags,
      );

      _checkIns = [result.checkIn, ..._checkIns];
      _latestInsight = result.insight;

      if (result.aiWarning != null) {
        _feedbackTitle = 'Check-in salvo com análise local';
        _feedbackMessage = result.aiWarning;
      } else if (!result.insight.isLocalFallback) {
        _feedbackTitle = 'Check-in salvo e analisado pelo Gemini!';
        _feedbackMessage = result.insight.summary;
      } else if (stressLevel >= 7 ||
          anxietyLevel >= 7 ||
          effectiveSleepHours < 6.0) {
        _feedbackTitle = 'Check-in salvo com sucesso!';
        _feedbackMessage =
            'Notamos sinais de sobrecarga, ansiedade ou sono curto hoje. Que tal fazer 1 minuto de Respiração Guiada na aba Autocuidado?';
      } else {
        _feedbackTitle = 'Check-in salvo com sucesso!';
        _feedbackMessage =
            'Ótimo trabalho mantendo sua consistência diária! Confira seus padrões na aba Análise IA.';
      }
      return true;
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
      return false;
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<void> deleteCheckIn(String id) async {
    _errorMessage = null;
    try {
      await _repository.deleteCheckIn(id);
      _checkIns = _checkIns.where((e) => e.id != id).toList();
      _latestInsight = _checkIns.isEmpty
          ? null
          : BehavioralAnalyzer.buildOfflineInsight(_checkIns);
      _safeNotify();
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
      _safeNotify();
    }
  }

  Future<void> refreshAiAnalysis() async {
    if (_checkIns.isEmpty) return;

    _isSubmitting = true;
    _errorMessage = null;
    _safeNotify();

    try {
      _latestInsight = await _repository.refreshAiInsight(_checkIns);
      _feedbackTitle = isGeminiEnabled
          ? 'Análise atualizada pelo Gemini!'
          : 'Análise comportamental atualizada';
      _feedbackMessage = _latestInsight?.summary;
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
    } finally {
      _isSubmitting = false;
      _safeNotify();
    }
  }

  Future<void> simulateBurnout() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      _checkIns = await _repository.simulateBurnout();
      _latestInsight = BehavioralAnalyzer.buildOfflineInsight(_checkIns);
      _feedbackTitle = 'Cenário de Alerta de Exaustão ativado!';
      _feedbackMessage =
          'Explore as abas Análise IA e Autocuidado para ver como o PulseCare reage preventivamente.';
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> restoreDemoBaseline() async {
    _isLoading = true;
    _errorMessage = null;
    _feedbackTitle = null;
    _feedbackMessage = null;
    _safeNotify();

    try {
      _checkIns = await _repository.restoreDemoBaseline();
      _latestInsight = BehavioralAnalyzer.buildOfflineInsight(_checkIns);
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }
}
