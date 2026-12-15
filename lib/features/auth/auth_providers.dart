import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../../app/app_dependencies.dart';
import '../../core/contracts/contracts.dart';
import '../../core/fakes/fake_auth_repository.dart';
import '../../core/theme/theme_view_model.dart';
import '../../core/voice/device_voice_service.dart';
import '../../core/voice/voice_settings.dart';
import '../profile/repositories/profile_repository.dart';
import '../profile/view_models/profile_view_model.dart';
import 'data_sources/players_store.dart';
import 'data_sources/players_tables.dart';
import 'repositories/firebase_auth_repository.dart';
import 'view_models/auth_view_model.dart';

/// Part 1's providers. Swap a fake for the real version here, in one line.
/// Register Part 1's tables (players) on `deps.database` here too.
List<SingleChildWidget> authProviders(AppDependencies deps) {
  // First in buildProviders: other parts' tables may point to players.
  deps.database.registerTables(playersTables);
  final players = PlayersStore(deps.database);
  final voiceSettings = VoiceSettings(preferences: deps.preferences);

  return [
    // Reads the saved choice at once, so the first frame has the right theme.
    ChangeNotifierProvider<ThemeViewModel>(
      create: (_) => ThemeViewModel(preferences: deps.preferences),
    ),
    Provider<PlayersStore>.value(value: players),
    // The fake stays for tests and for a build without Firebase configured.
    Provider<AuthRepository>(
      create: (_) => deps.firebaseReady
          ? FirebaseAuthRepository(
              auth: FirebaseAuth.instance,
              firestore: FirebaseFirestore.instance,
              players: players,
            )
          : FakeAuthRepository(),
      dispose: (_, repository) {
        if (repository is FirebaseAuthRepository) repository.dispose();
      },
    ),
    // Above the router, so a screen's loading/error state survives rotation.
    ChangeNotifierProvider<AuthViewModel>(
      create: (context) => AuthViewModel(repository: context.read<AuthRepository>()),
    ),
    Provider<VoiceSettings>.value(value: voiceSettings),
    // Real text-to-speech and speech recognition; speaks at the rate from settings.
    Provider<VoiceService>(
      create: (_) => DeviceVoiceService(settings: voiceSettings),
      dispose: (_, voice) => voice.stop(),
    ),
    // Above the router, so the profile tab keeps its state when tabs or layouts change.
    ChangeNotifierProvider<ProfileViewModel>(
      create: (context) => ProfileViewModel(
        auth: context.read<AuthRepository>(),
        profile: ProfileRepository(
          players: players,
          firestore: deps.firebaseReady ? FirebaseFirestore.instance : null,
        ),
        voice: context.read<VoiceSettings>(),
      ),
    ),
  ];
}
