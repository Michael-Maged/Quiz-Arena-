import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/spacing.dart';
import '../../../core/theme/theme_view_model.dart';
import '../../../core/voice/voice_settings.dart';
import '../view_models/profile_view_model.dart';

/// The Profile & Settings tab of the Arena screen (screen 6). Owner: Part 1.
///
/// Nickname and avatar, theme (light / dark / system), voice on/off and speech
/// rate, and logout. Every setting is saved as soon as it changes.
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  /// The icon shown for each avatar ID in [ProfileViewModel.avatars].
  static IconData avatarIcon(String avatar) => switch (avatar) {
        'rocket' => Icons.rocket_launch,
        'pets' => Icons.pets,
        'star' => Icons.star,
        'bolt' => Icons.bolt,
        'psychology' => Icons.psychology,
        _ => Icons.person,
      };

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ProfileViewModel>().load();
    });
  }

  Future<void> _logOut(ProfileViewModel vm) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: Text(
          vm.player?.isGuest ?? false
              ? 'You are a guest: logging out gives you a new guest name next time.'
              : 'You can log in again with your email and password.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await vm.signOut();
    if (ok && mounted) context.go(Routes.login);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final theme = context.watch<ThemeViewModel>();
    final spacing = context.spacing;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final player = vm.player;
    final isGuest = player?.isGuest ?? true;

    Widget section(String title) => Padding(
          padding: EdgeInsets.only(top: spacing.lg, bottom: spacing.sm),
          child: Text(title, style: text.titleMedium?.copyWith(color: scheme.primary)),
        );

    return Center(
      child: ConstrainedBox(
        // On tablets the settings stay a readable width instead of stretching.
        constraints: const BoxConstraints(maxWidth: 600),
        child: ListView(
          padding: EdgeInsets.all(spacing.md),
          children: [
            // ---------- who the player is ----------
            Center(
              child: CircleAvatar(
                radius: 44,
                backgroundColor: scheme.primaryContainer,
                foregroundColor: scheme.onPrimaryContainer,
                child: Icon(ProfileTab.avatarIcon(vm.avatar), size: 48),
              ),
            ),
            SizedBox(height: spacing.sm),
            Text(
              player?.nickname ?? 'Not signed in',
              style: text.headlineSmall,
              textAlign: TextAlign.center,
            ),
            Text(
              isGuest ? 'Guest' : 'Member',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (isGuest) ...[
              SizedBox(height: spacing.sm),
              Center(
                child: TextButton(
                  onPressed: () => context.push(Routes.register),
                  child: const Text('Create an account to keep your name'),
                ),
              ),
            ],

            // ---------- avatar ----------
            section('Avatar'),
            Wrap(
              spacing: spacing.sm,
              runSpacing: spacing.sm,
              children: [
                for (final avatar in ProfileViewModel.avatars)
                  IconButton(
                    tooltip: 'Avatar $avatar',
                    isSelected: avatar == vm.avatar,
                    style: IconButton.styleFrom(
                      backgroundColor: avatar == vm.avatar
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHighest,
                      foregroundColor: avatar == vm.avatar
                          ? scheme.onPrimaryContainer
                          : scheme.onSurfaceVariant,
                    ),
                    icon: Icon(ProfileTab.avatarIcon(avatar)),
                    onPressed: () => vm.setAvatar(avatar),
                  ),
              ],
            ),

            // ---------- theme ----------
            section('Theme'),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined),
                  label: Text('Light'),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined),
                  label: Text('Dark'),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.phone_android),
                  label: Text('System'),
                ),
              ],
              selected: {theme.mode},
              onSelectionChanged: (selection) => theme.setMode(selection.first),
            ),

            // ---------- voice ----------
            section('Voice'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Voice'),
              subtitle: const Text('Read questions aloud and listen for voice commands'),
              value: vm.voiceEnabled,
              onChanged: vm.setVoiceEnabled,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              enabled: vm.voiceEnabled,
              title: const Text('Speech rate'),
              subtitle: Slider(
                value: vm.speechRate,
                min: VoiceSettings.minRate,
                max: VoiceSettings.maxRate,
                divisions: 6,
                label: vm.speechRate.toStringAsFixed(2),
                onChanged: vm.voiceEnabled ? vm.setSpeechRate : null,
              ),
            ),

            // ---------- logout ----------
            SizedBox(height: spacing.lg),
            if (vm.error != null)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.sm),
                child: Text(
                  vm.error!,
                  style: text.bodyMedium?.copyWith(color: scheme.error),
                  textAlign: TextAlign.center,
                ),
              ),
            OutlinedButton.icon(
              onPressed: vm.signingOut || player == null ? null : () => _logOut(vm),
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }
}
