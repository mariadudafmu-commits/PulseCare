import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/error_translator.dart';
import '../../domain/models/ai_insight.dart';
import '../../domain/models/check_in.dart';

/// Wraps Supabase Auth, Postgres queries, and the Gemini Edge Function.
class SupabaseWellnessService {
  SupabaseWellnessService(this._client);

  final SupabaseClient _client;

  User? get currentUser => _client.auth.currentUser;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(email: email, password: password);
  }

  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    return _client.auth.signUp(
      email: email,
      password: password,
      data: {'display_name': displayName},
      emailRedirectTo: AppConfig.authRedirectUrl,
    );
  }

  Future<void> resetPassword({required String email}) async {
    await _client.auth.resetPasswordForEmail(
      email,
      redirectTo: AppConfig.authRedirectUrl,
    );
  }

  Future<void> resendSignupConfirmation({required String email}) async {
    await _client.auth.resend(
      type: OtpType.signup,
      email: email,
      emailRedirectTo: AppConfig.authRedirectUrl,
    );
  }

  Future<void> updatePassword(String newPassword) async {
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<List<CheckIn>> fetchCheckIns() async {
    final user = currentUser;
    if (user == null) return <CheckIn>[];

    final rows = await _client
        .from('check_ins')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(30);

    return (rows as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(CheckIn.fromJson)
        .toList();
  }

  Future<CheckIn> insertCheckIn({
    required int mood,
    required double sleepHours,
    required SleepQuality sleepQuality,
    required int stressLevel,
    int anxietyLevel = 4,
    bool sleepLogged = true,
    String? note,
    List<String> tags = const <String>[],
  }) async {
    final user = currentUser;
    if (user == null) {
      throw const UserFacingException(
        'Sua sessão expirou. Entre novamente para salvar seu check-in.',
      );
    }

    final draft = CheckIn(
      id: '',
      mood: mood,
      sleepHours: sleepHours,
      sleepQuality: sleepQuality,
      stressLevel: stressLevel,
      anxietyLevel: anxietyLevel,
      sleepLogged: sleepLogged,
      note: note,
      tags: tags,
      createdAt: DateTime.now(),
    );

    final row = await _client
        .from('check_ins')
        .insert(draft.toSupabaseInsert(user.id))
        .select()
        .single();

    return CheckIn.fromJson(row);
  }

  Future<void> deleteCheckIn(String checkInId) async {
    final user = currentUser;
    if (user == null) return;

    await _client
        .from('check_ins')
        .delete()
        .eq('id', checkInId)
        .eq('user_id', user.id);
  }

  Future<AiInsight?> fetchLatestInsight() async {
    final user = currentUser;
    if (user == null) return null;

    final row = await _client
        .from('ai_insights')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (row == null) return null;
    return AiInsight.fromJson(row);
  }

  Future<AiInsight> saveInsight(AiInsight insight) async {
    final user = currentUser;
    if (user == null) return insight;

    final row = await _client
        .from('ai_insights')
        .insert(insight.toSupabaseInsert(user.id))
        .select()
        .single();

    return AiInsight.fromJson(row);
  }

  Future<AiInsight> invokeAnalyzeCheckIn(String checkInId) async {
    final response = await _client.functions
        .invoke('analyze-checkin', body: {'check_in_id': checkInId})
        .timeout(const Duration(seconds: 22));

    final data = response.data;
    if (data is Map<String, dynamic>) {
      if (data['error'] != null) {
        throw Exception(data['error'].toString());
      }
      return AiInsight.fromJson(data);
    }

    throw Exception('Resposta inesperada da Edge Function analyze-checkin.');
  }
}
