import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:knit/core/result.dart';
import 'package:knit/shared/identity/models/nickname.dart';
import 'package:knit/shared/identity/models/profile.dart';
import 'package:knit/features/profile/profile_controller.dart';
import 'package:knit/features/profile/profile_message.dart';
import 'package:knit/features/profile/profile_message_text.dart';
import 'package:knit/features/profile/profile_outcomes.dart';
import 'package:knit/shared/identity/profile_repository.dart';
import 'package:knit/features/profile/profile_state.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The Profile / identity screen (spec §5/§7.4.7): the device's handle, an
/// editable nickname ("you can change it anytime"), and the full public key,
/// the real identity, with copy. Reached from the Timeline app bar.
final class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.profiles});

  final ProfileRepository profiles;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

final class _ProfilePageState extends State<ProfilePage> {
  late final ProfileController _profile;

  @override
  void initState() {
    super.initState();
    _profile = ProfileController(profiles: widget.profiles);
    unawaited(_profile.load());
  }

  @override
  void dispose() {
    _profile.dispose();
    super.dispose();
  }

  Future<void> _editNickname(Profile profile) async {
    final typed = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(initial: profile.nickname),
    );
    if (typed == null || !mounted) return;
    final outcome = await _profile.rename(typed);
    if (!mounted) return;
    switch (outcome) {
      case Renamed() || RenameUnchanged() || RenameRefused():
        break;
      case RenameInvalid(:final message) || RenameFailed(:final message):
        _show(message);
    }
  }

  void _show(ProfileMessage message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message.text(context))));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: ListenableBuilder(
        listenable: _profile,
        builder: (context, _) => switch (_profile.state) {
          ProfileLoading() => const Center(child: CircularProgressIndicator()),
          ProfileFailed(:final message) => _ErrorView(
            message: message.text(context),
            onRetry: _profile.load,
          ),
          ProfileLoaded(:final profile, :final renaming) => _ProfileBody(
            profile: profile,
            renaming: renaming,
            onRefresh: _profile.load,
            onEditNickname: () => _editNickname(profile),
          ),
        },
      ),
    );
  }
}

final class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.profile,
    required this.renaming,
    required this.onRefresh,
    required this.onEditNickname,
  });

  final Profile profile;
  final bool renaming;
  final Future<void> Function() onRefresh;
  final VoidCallback onEditNickname;

  /// Deterministic avatar hue from the fingerprint (§5): same key, same color.
  Color get _avatarColor {
    final v = int.tryParse(profile.fingerprint, radix: 16) ?? 0;
    return HSLColor.fromAHSL(1, (v % 360).toDouble(), 0.55, 0.5).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: _avatarColor,
                  child: Text(
                    profile.nickname.isEmpty
                        ? '?'
                        : profile.nickname.substring(0, 1).toUpperCase(),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  profile.handle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.badge_outlined),
            title: Text(
              l10n.profileNicknameLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            subtitle: Text(
              profile.nickname.isEmpty ? l10n.labelUntitled : profile.nickname,
              style: theme.textTheme.bodyLarge,
            ),
            trailing: renaming
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : IconButton(
                    tooltip: l10n.profileEditNickname,
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: onEditNickname,
                  ),
          ),
          const Divider(height: 32),
          Row(
            children: [
              Icon(
                Icons.key_outlined,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Text(
                l10n.profilePublicKeyLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _PubkeyBox(publicKeyHex: profile.publicKeyHex),
        ],
      ),
    );
  }
}

/// The "edit nickname" prompt; pops the typed text. Save is off while the
/// text is not a [Nickname]. Owns its [TextEditingController] so it's disposed
/// only when the dialog route is removed (disposing on `showDialog` return
/// races the exit animation, which still rebuilds the `TextField`).
final class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

final class _RenameDialogState extends State<_RenameDialog> {
  late final TextEditingController _field = TextEditingController(
    text: widget.initial,
  );

  bool get _isNickname => Nickname.parse(_field.text) is Ok;

  void _save() {
    if (_isNickname) Navigator.of(context).pop(_field.text);
  }

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.profileRenameTitle),
      content: TextField(
        controller: _field,
        autofocus: true,
        maxLength: Nickname.maxLength,
        decoration: InputDecoration(hintText: l10n.profileRenameHint),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.actionCancel),
        ),
        ListenableBuilder(
          listenable: _field,
          builder: (context, _) => FilledButton(
            onPressed: _isNickname ? _save : null,
            child: Text(l10n.actionSave),
          ),
        ),
      ],
    );
  }
}

final class _PubkeyBox extends StatelessWidget {
  const _PubkeyBox({required this.publicKeyHex});
  final String publicKeyHex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              publicKeyHex,
              maxLines: 2,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
          IconButton(
            tooltip: l10n.profileCopyKey,
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: publicKeyHex)));
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(l10n.profileKeyCopied)));
            },
          ),
        ],
      ),
    );
  }
}

final class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: onRetry,
              child: Text(AppLocalizations.of(context).actionRetry),
            ),
          ],
        ),
      ),
    );
  }
}
