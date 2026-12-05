import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'data/repositories/wellness_repository.dart';
import 'data/services/gemini_direct_service.dart';
import 'data/services/local_storage_service.dart';
import 'data/services/supabase_wellness_service.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';
import 'ui/features/auth/views/auth_view.dart';
import 'ui/features/home/view_models/wellness_view_model.dart';
import 'ui/features/home/views/pulse_shell_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final isAndroidRuntime =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  if (!isAndroidRuntime) {
    runApp(const _AndroidOnlyNoticeApp());
    return;
  }

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
    );
  }

  runApp(const PulseCareApp());
}

class PulseCareApp extends StatelessWidget {
  const PulseCareApp({super.key, this.repositoryOverride});

  /// Allows injecting a deterministic repository in widget tests.
  final WellnessRepository? repositoryOverride;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PulseCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    if (repositoryOverride != null) {
      return _ManagedShellHost(repository: repositoryOverride!);
    }

    final directGemini = AppConfig.isDirectGeminiConfigured
        ? GeminiDirectService()
        : null;

    if (!AppConfig.isSupabaseConfigured) {
      return _ManagedShellHost(
        repository: LocalWellnessRepository(
          storage: LocalStorageService(),
          directGemini: directGemini,
        ),
      );
    }

    final supabaseService = SupabaseWellnessService(Supabase.instance.client);
    return _SupabaseAuthGate(
      service: supabaseService,
      directGemini: directGemini,
    );
  }
}

/// Owns the [WellnessViewModel] lifecycle cleanly so it is never recreated on
/// rebuild or leaked when unmounted.
class _ManagedShellHost extends StatefulWidget {
  const _ManagedShellHost({required this.repository});

  final WellnessRepository repository;

  @override
  State<_ManagedShellHost> createState() => _ManagedShellHostState();
}

class _ManagedShellHostState extends State<_ManagedShellHost> {
  late final WellnessViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = WellnessViewModel(repository: widget.repository);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PulseShellView(viewModel: _viewModel);
  }
}

class _SupabaseAuthGate extends StatefulWidget {
  const _SupabaseAuthGate({required this.service, this.directGemini});

  final SupabaseWellnessService service;
  final GeminiDirectService? directGemini;

  @override
  State<_SupabaseAuthGate> createState() => _SupabaseAuthGateState();
}

class _SupabaseAuthGateState extends State<_SupabaseAuthGate> {
  late final AuthViewModel _authViewModel;
  late final StreamSubscription<AuthState> _authSubscription;

  WellnessViewModel? _wellnessViewModel;
  String? _activeUserId;

  @override
  void initState() {
    super.initState();
    _authViewModel = AuthViewModel(authService: widget.service);
    _syncUser(widget.service.currentUser);
    _authSubscription = widget.service.onAuthStateChange.listen((authState) {
      if (!mounted) return;
      final nextUser = authState.session?.user ?? widget.service.currentUser;
      if (nextUser?.id != _activeUserId) {
        setState(() => _syncUser(nextUser));
      }
    });
  }

  void _syncUser(User? user) {
    if (user == null) {
      _activeUserId = null;
      _wellnessViewModel?.dispose();
      _wellnessViewModel = null;
      return;
    }

    if (_activeUserId != user.id || _wellnessViewModel == null) {
      _activeUserId = user.id;
      _wellnessViewModel?.dispose();
      _wellnessViewModel = WellnessViewModel(
        repository: SupabaseWellnessRepository(
          service: widget.service,
          directGemini: widget.directGemini,
        ),
      );
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _authViewModel.dispose();
    _wellnessViewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = _wellnessViewModel;
    final userId = _activeUserId;
    if (vm == null || userId == null) {
      return AuthView(viewModel: _authViewModel);
    }

    return PulseShellView(
      key: ValueKey(userId),
      viewModel: vm,
      onSignOut: widget.service.signOut,
    );
  }
}

class _AndroidOnlyNoticeApp extends StatelessWidget {
  const _AndroidOnlyNoticeApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PulseCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.android_rounded,
                      size: 56,
                      color: AppTheme.primaryDeep,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'PulseCare — Exclusivo para Android',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Esta versão está disponível apenas para dispositivos Android no momento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.mutedInk),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
