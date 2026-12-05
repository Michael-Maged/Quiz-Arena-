import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/contracts.dart';
import 'package:quiz_arena/core/database/app_database.dart';
import 'package:quiz_arena/core/fakes/fake_auth_repository.dart';
import 'package:quiz_arena/core/voice/voice_settings.dart';
import 'package:quiz_arena/features/auth/data_sources/players_store.dart';
import 'package:quiz_arena/features/auth/data_sources/players_tables.dart';
import 'package:quiz_arena/features/profile/repositories/profile_repository.dart';
import 'package:quiz_arena/features/profile/view_models/profile_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _ali = PlayerProfile(uid: 'u1', nickname: 'Ali');
const _guest = PlayerProfile(uid: 'g1', nickname: 'Guest_g1', isGuest: true);

void main() {
  setUpAll(sqfliteFfiInit);

  late AppDatabase database;
  late PlayersStore players;
  late FakeFirebaseFirestore firestore;
  late SharedPreferences prefs;

  setUp(() async {
    database = AppDatabase(databaseFactory: databaseFactoryFfi, path: inMemoryDatabasePath)
      ..registerTables(playersTables);
    players = PlayersStore(database);
    await players.save(_ali);
    await players.save(_guest);
    firestore = FakeFirebaseFirestore();
    await firestore.doc('players/u1').set({'nickname': 'Ali', 'avatar': null});
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  tearDown(() => database.close());

  ProfileViewModel build({PlayerProfile? player = _ali, FakeAuthRepository? auth}) =>
      ProfileViewModel(
        auth: auth ?? FakeAuthRepository(signedInAs: player),
        profile: ProfileRepository(players: players, firestore: firestore),
        voice: VoiceSettings(preferences: prefs),
      );

  group('VoiceSettings', () {
    test('voice is on at normal speed by default', () {
      final voice = VoiceSettings(preferences: prefs);
      expect(voice.enabled, isTrue);
      expect(voice.rate, VoiceSettings.defaultRate);
    });

    test('settings are saved for the next launch', () async {
      await VoiceSettings(preferences: prefs).setEnabled(false);
      await VoiceSettings(preferences: prefs).setRate(0.8);

      final next = VoiceSettings(preferences: prefs);
      expect(next.enabled, isFalse);
      expect(next.rate, 0.8);
    });

    test('the rate stays within the allowed range', () async {
      final voice = VoiceSettings(preferences: prefs);
      await voice.setRate(5);
      expect(voice.rate, VoiceSettings.maxRate);
      await voice.setRate(0);
      expect(voice.rate, VoiceSettings.minRate);
    });
  });

  group('avatar', () {
    test('starts with the first avatar when none is saved', () async {
      final vm = build();
      await vm.load();
      expect(vm.avatar, ProfileViewModel.avatars.first);
    });

    test('a member avatar is saved locally and in Firestore', () async {
      final vm = build();
      await vm.setAvatar('rocket');

      expect(vm.avatar, 'rocket');
      expect(await players.avatar('u1'), 'rocket');
      expect((await firestore.doc('players/u1').get()).data()!['avatar'], 'rocket');
      // A new view-model loads it again.
      final next = build();
      await next.load();
      expect(next.avatar, 'rocket');
    });

    test('a guest avatar stays on the device', () async {
      final vm = build(player: _guest);
      await vm.setAvatar('pets');

      expect(await players.avatar('g1'), 'pets');
      expect((await firestore.doc('players/g1').get()).exists, isFalse);
    });

    test('an unknown avatar is ignored', () async {
      final vm = build();
      await vm.setAvatar('dragon');
      expect(vm.avatar, ProfileViewModel.avatars.first);
    });
  });

  test('voice switches go through the settings and notify', () async {
    final vm = build();
    var notified = 0;
    vm.addListener(() => notified++);

    await vm.setVoiceEnabled(false);
    await vm.setSpeechRate(0.75);

    expect(vm.voiceEnabled, isFalse);
    expect(vm.speechRate, 0.75);
    expect(notified, 2);
  });

  test('signOut signs the player out', () async {
    final auth = FakeAuthRepository(signedInAs: _ali);
    final vm = build(auth: auth);

    expect(await vm.signOut(), isTrue);
    expect(auth.currentPlayer, isNull);
    expect(vm.signingOut, isFalse);
  });
}
