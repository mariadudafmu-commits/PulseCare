import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../core/config/app_config.dart';
import '../../domain/models/ai_insight.dart';
import '../../domain/models/check_in.dart';
import '../../domain/services/behavioral_analyzer.dart';

/// Optional direct Gemini Interactions API client for local development/testing
/// when `GEMINI_API_KEY` is provided in `env.json` and the Supabase Edge
/// Function has not been deployed yet.
class GeminiDirectService {
  GeminiDirectService({String? apiKey, String? model, http.Client? httpClient})
    : _apiKey = apiKey ?? AppConfig.geminiApiKey,
      _model = model ?? AppConfig.geminiModel,
      _httpClient = httpClient ?? http.Client();

  final String _apiKey;
  final String _model;
  final http.Client _httpClient;

  bool get isConfigured => _apiKey.trim().isNotEmpty;

  static final Uri _endpoint = Uri.parse(
    'https://generativelanguage.googleapis.com/v1beta/interactions',
  );

  static const Map<String, Object> _insightJsonSchema = {
    'type': 'object',
    'properties': {
      'risk_level': {
        'type': 'string',
        'enum': ['low', 'moderate', 'high'],
      },
      'risk_score': {'type': 'integer'},
      'headline': {'type': 'string'},
      'summary': {'type': 'string'},
      'detected_patterns': {
        'type': 'array',
        'items': {'type': 'string'},
      },
      'recommendations': {
        'type': 'array',
        'items': {
          'type': 'object',
          'properties': {
            'title': {'type': 'string'},
            'description': {'type': 'string'},
            'category': {
              'type': 'string',
              'enum': ['breathing', 'pause', 'sleep', 'reflection', 'support'],
            },
            'duration_minutes': {'type': 'integer'},
          },
          'required': ['title', 'description', 'category', 'duration_minutes'],
        },
      },
      'seek_professional_help': {'type': 'boolean'},
    },
    'required': [
      'risk_level',
      'risk_score',
      'headline',
      'summary',
      'detected_patterns',
      'recommendations',
      'seek_professional_help',
    ],
  };

  Future<AiInsight> analyzeCheckIns(
    List<CheckIn> checkIns, {
    String? checkInId,
  }) async {
    if (!isConfigured) {
      throw StateError('GEMINI_API_KEY não configurada.');
    }

    final summary = BehavioralAnalyzer.summarize(checkIns);
    final recent = checkIns.take(14).toList();

    final payloadPrompt = jsonEncode({
      'escala': 'humor 1..5 (5 melhor), sono em horas (3.0..10.0) + qualidade (Ruim/Regular/Boa/Reparadora), estresse 1..10 (10 pior)',
      'resumo_estatistico_7_dias': {
        'registros': summary.totalCheckIns,
        'humor_medio': summary.avgMood,
        'sono_medio_horas': summary.avgSleepHours,
        'estresse_medio': summary.avgStress,
        'indice_risco_base': summary.riskScore,
      },
      'check_ins_mais_recentes': recent
          .map(
            (c) => {
              'data': c.createdAt.toIso8601String(),
              'humor': c.mood,
              'sono_horas': c.sleepHours,
              'sono_qualidade': c.sleepQuality.label,
              'estresse': c.stressLevel,
              'tags': c.tags,
              'nota': c.note ?? '',
            },
          )
          .toList(),
    });

    final candidateModels = <String>[
      _model,
      if (_model != 'gemini-3.5-flash-lite') 'gemini-3.5-flash-lite',
    ];

    http.Response? response;
    String usedModel = _model;

    for (final candidate in candidateModels) {
      usedModel = candidate;
      response = await _httpClient
          .post(
            _endpoint,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': _apiKey,
              'Api-Revision': '2026-05-20',
            },
            body: jsonEncode({
              'model': candidate,
              'store': false,
              'system_instruction':
                  'Você é o assistente preventivo de bem-estar emocional do app PulseCare (Android), voltado para estudantes universitários e jovens profissionais no Brasil. '
                  'Analise tendências de humor, sono (horas e qualidade), estresse (1 a 10) e notas curtas de forma acolhedora, prática e objetiva, sem fazer diagnósticos clínicos ou médicos. '
                  'Alinhe risk_score com o índice base calculado e sugira micro-ações práticas de 1 a 10 minutos (respiração 4-4-4, 4-7-8, pausa ativa de 2 min). '
                  'Se detectar estresse alto recorrente, sono curto persistente ou exaustão intensa (risk_score >= 65), defina seek_professional_help=true e recomende apoio profissional ou CVV 188.',
              'input':
                  'Analise o histórico recente do usuário e gere recomendações personalizadas:\n$payloadPrompt',
              'response_format': {
                'type': 'text',
                'mime_type': 'application/json',
                'schema': _insightJsonSchema,
              },
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (response.statusCode != 503 && response.statusCode != 429) {
        break;
      }
    }

    if (response == null ||
        response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Gemini API respondeu HTTP ${response?.statusCode}: ${response?.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Resposta JSON inválida da Gemini API.');
    }

    final outputText = _extractOutputText(decoded);
    if (outputText.isEmpty) {
      throw Exception('Gemini API retornou resposta vazia.');
    }

    final parsed = jsonDecode(outputText);
    if (parsed is! Map<String, dynamic>) {
      throw Exception('Structured output inválido retornado pelo Gemini.');
    }

    return AiInsight.fromJson({
      ...parsed,
      'id': 'gemini-${DateTime.now().millisecondsSinceEpoch}',
      'check_in_id': checkInId ?? (recent.isNotEmpty ? recent.first.id : null),
      'model': usedModel,
      'created_at': DateTime.now().toIso8601String(),
      'is_local_fallback': false,
    });
  }

  String _extractOutputText(Map<String, dynamic> interaction) {
    final direct = interaction['output_text'];
    if (direct is String && direct.trim().isNotEmpty) {
      return direct.trim();
    }

    final steps = interaction['steps'];
    if (steps is List) {
      final buffer = StringBuffer();
      for (final step in steps.whereType<Map<String, dynamic>>()) {
        if (step['type'] == 'model_output') {
          final content = step['content'];
          if (content is List) {
            for (final part in content.whereType<Map<String, dynamic>>()) {
              if (part['type'] == 'text' && part['text'] is String) {
                buffer.write(part['text']);
              }
            }
          }
        }
      }
      if (buffer.isNotEmpty) return buffer.toString().trim();
    }

    return '';
  }
}
