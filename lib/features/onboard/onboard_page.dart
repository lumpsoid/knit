import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:knit/core/files/domain/file_ports.dart';
import 'package:knit/features/onboard/onboard_controller.dart';
import 'package:knit/features/onboard/onboard_message_text.dart';
import 'package:knit/features/onboard/onboard_state.dart';
import 'package:knit/features/timeline/presentation/timeline_route.dart';
import 'package:knit/l10n/app_localizations.dart';
import 'package:knit/shared/backup/backup_import_repository.dart';
import 'package:knit/shared/identity/models/nickname.dart';
import 'package:knit/shared/identity/models/profile.dart';
import 'package:knit/shared/identity/profile_repository.dart';

/// The first-run identity ceremony (spec §5): welcome → nickname → explain →
/// generate (with a visible "minting" moment) → reveal → into the timeline.
/// The welcome also restores a backup: pick it → passphrase → restoring →
/// the same reveal, as a "welcome back".
final class OnboardPage extends StatefulWidget {
  const OnboardPage({
    super.key,
    required this.profiles,
    required this.backupSource,
    required this.backups,
  });

  final ProfileRepository profiles;
  final FileSourcePort backupSource;
  final BackupImportRepository backups;

  @override
  State<OnboardPage> createState() => _OnboardPageState();
}

final class _OnboardPageState extends State<OnboardPage> {
  late final OnboardController _onboard;
  final TextEditingController _nicknameField = TextEditingController();
  final TextEditingController _passphraseField = TextEditingController();

  @override
  void initState() {
    super.initState();
    _onboard = OnboardController(
      profiles: widget.profiles,
      backupSource: widget.backupSource,
      backups: widget.backups,
    );
  }

  @override
  void dispose() {
    _onboard.dispose();
    _nicknameField.dispose();
    _passphraseField.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _onboard,
          builder: (context, _) {
            final state = _onboard.state;
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 350),
              child: KeyedSubtree(
                key: ValueKey(state.runtimeType),
                child: _stepView(state),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _stepView(OnboardState state) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      OnboardWelcome(:final picking, :final error) => _WelcomeView(
        error: error?.text(context),
        picking: picking,
        onGetStarted: _onboard.getStarted,
        onRestore: () => unawaited(_onboard.pickBackup()),
      ),
      OnboardNaming(:final canContinue) => _NicknameView(
        field: _nicknameField,
        canContinue: canContinue,
        onChanged: _onboard.typeNickname,
        onContinue: _onboard.submitNickname,
        onBack: () => unawaited(_onboard.back()),
      ),
      OnboardExplaining(:final nickname, :final error) => _ExplainView(
        nickname: nickname.value,
        error: error?.text(context),
        onGenerate: () => unawaited(_onboard.generate()),
        onBack: () => unawaited(_onboard.back()),
      ),
      OnboardGenerating() => _GeneratingView(
        title: l10n.onboardGeneratingTitle,
        body: l10n.onboardGeneratingBody,
      ),
      OnboardPassphrase(:final backup, :final error) => _RestorePassphraseView(
        field: _passphraseField,
        createdAtMs: backup.createdAtMs,
        error: error?.text(context),
        onRestore: () => unawaited(_onboard.restore(_passphraseField.text)),
        onBack: () {
          _passphraseField.clear();
          unawaited(_onboard.back());
        },
      ),
      OnboardRestoring() => _GeneratingView(
        title: l10n.onboardRestoringTitle,
        body: l10n.onboardRestoringBody,
      ),
      OnboardRevealed(:final profile, :final restored) => _RevealView(
        profile: profile,
        restored: restored,
        onEnter: () => context.go(TimelineRoute.path),
      ),
    };
  }
}

// --- Steps -----------------------------------------------------------------

final class _WelcomeView extends StatelessWidget {
  const _WelcomeView({
    required this.error,
    required this.picking,
    required this.onGetStarted,
    required this.onRestore,
  });

  /// Why the last restore didn't go through.
  final String? error;

  /// While the backup picker is open: both actions wait for it.
  final bool picking;
  final VoidCallback onGetStarted;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return _Frame(
      children: [
        const Spacer(),
        Icon(Icons.hub_outlined, size: 96, color: theme.colorScheme.primary),
        const SizedBox(height: 32),
        Text(
          l10n.onboardWelcomeTitle,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.onboardWelcomeBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        if (error case final error?) ...[
          Text(
            error,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
        ],
        FilledButton(
          onPressed: picking ? null : onGetStarted,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(l10n.onboardGetStarted),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: picking ? null : onRestore,
          child: Text(l10n.onboardRestore),
        ),
      ],
    );
  }
}

final class _RestorePassphraseView extends StatelessWidget {
  const _RestorePassphraseView({
    required this.field,
    required this.createdAtMs,
    required this.error,
    required this.onRestore,
    required this.onBack,
  });

  final TextEditingController field;
  final int createdAtMs;
  final String? error;
  final VoidCallback onRestore;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final date = DateFormat.yMMMd(
      Localizations.localeOf(context).toString(),
    ).format(DateTime.fromMillisecondsSinceEpoch(createdAtMs));
    return _Frame(
      onBack: onBack,
      children: [
        const SizedBox(height: 24),
        Icon(
          Icons.settings_backup_restore,
          size: 64,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 24),
        Text(
          l10n.onboardRestoreTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.onboardRestoreBody(date),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: field,
          autofocus: true,
          obscureText: true,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: l10n.settingsPassphraseLabel,
            errorText: error,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => onRestore(),
        ),
        const Spacer(),
        FilledButton(
          onPressed: onRestore,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(l10n.onboardRestoreAction),
        ),
      ],
    );
  }
}

final class _NicknameView extends StatelessWidget {
  const _NicknameView({
    required this.field,
    required this.canContinue,
    required this.onChanged,
    required this.onContinue,
    required this.onBack,
  });

  final TextEditingController field;
  final bool canContinue;
  final ValueChanged<String> onChanged;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return _Frame(
      onBack: onBack,
      children: [
        const SizedBox(height: 24),
        Text(
          l10n.onboardNicknameTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.onboardNicknameBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: field,
          autofocus: true,
          textInputAction: TextInputAction.done,
          maxLength: Nickname.maxLength,
          decoration: InputDecoration(
            labelText: l10n.onboardNicknameLabel,
            hintText: l10n.onboardNicknameHint,
            border: const OutlineInputBorder(),
          ),
          onChanged: onChanged,
          onSubmitted: (_) {
            if (canContinue) onContinue();
          },
        ),
        const Spacer(),
        FilledButton(
          onPressed: canContinue ? onContinue : null,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(l10n.actionContinue),
        ),
      ],
    );
  }
}

final class _ExplainView extends StatelessWidget {
  const _ExplainView({
    required this.nickname,
    required this.error,
    required this.onGenerate,
    required this.onBack,
  });

  final String nickname;
  final String? error;
  final VoidCallback onGenerate;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    return _Frame(
      onBack: onBack,
      children: [
        const SizedBox(height: 24),
        Icon(
          Icons.vpn_key_outlined,
          size: 64,
          color: theme.colorScheme.primary,
        ),
        const SizedBox(height: 24),
        Text(
          l10n.onboardExplainTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        _bullet(theme, Icons.fingerprint, l10n.onboardExplainKeyPair),
        _bullet(theme, Icons.lock_outline, l10n.onboardExplainPrivate),
        _bullet(
          theme,
          Icons.badge_outlined,
          l10n.onboardExplainNickname(nickname),
        ),
        if (error case final error?) ...[
          const SizedBox(height: 16),
          _ErrorBanner(message: error),
        ],
        const Spacer(),
        FilledButton.icon(
          onPressed: onGenerate,
          icon: const Icon(Icons.auto_awesome),
          label: Text(l10n.onboardGenerate),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        ),
      ],
    );
  }

  Widget _bullet(ThemeData theme, IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 22, color: theme.colorScheme.primary),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    ),
  );
}

final class _GeneratingView extends StatefulWidget {
  const _GeneratingView({required this.title, required this.body});
  final String title;
  final String body;

  @override
  State<_GeneratingView> createState() => _GeneratingViewState();
}

final class _GeneratingViewState extends State<_GeneratingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return _Frame(
      children: [
        const Spacer(),
        SizedBox(
          width: 120,
          height: 120,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation(theme.colorScheme.primary),
                ),
              ),
              ScaleTransition(
                scale: Tween<double>(begin: 0.9, end: 1.1).animate(
                  CurvedAnimation(parent: _anim, curve: Curves.easeInOut),
                ),
                child: Icon(
                  Icons.vpn_key,
                  size: 44,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        Text(
          widget.title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          widget.body,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        const Spacer(),
      ],
    );
  }
}

final class _RevealView extends StatelessWidget {
  const _RevealView({
    required this.profile,
    required this.restored,
    required this.onEnter,
  });
  final Profile profile;
  final bool restored;
  final VoidCallback onEnter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final avatarColor = _avatarColor(profile.fingerprint);
    return _Frame(
      children: [
        const SizedBox(height: 16),
        Text(
          restored ? l10n.onboardWelcomeBackTitle : l10n.onboardRevealTitle,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 24),
        CircleAvatar(
          radius: 44,
          backgroundColor: avatarColor,
          child: Text(
            profile.nickname.isEmpty
                ? '?'
                : profile.nickname.characters.first.toUpperCase(),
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
        const SizedBox(height: 4),
        Text(
          l10n.onboardKeyTagline,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        _PubkeyBox(publicKeyHex: profile.publicKeyHex),
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              Icons.shield_outlined,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.onboardPrivateKeyNote,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const Spacer(),
        FilledButton(
          onPressed: onEnter,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(l10n.onboardEnter),
        ),
      ],
    );
  }

  /// Deterministic avatar hue from the fingerprint (§5) — same key, same color.
  Color _avatarColor(String fingerprint) {
    final v = int.tryParse(fingerprint, radix: 16) ?? 0;
    return HSLColor.fromAHSL(1, (v % 360).toDouble(), 0.55, 0.5).toColor();
  }
}

// --- Shared bits -----------------------------------------------------------

/// A consistent padded column frame with an optional back button.
final class _Frame extends StatelessWidget {
  const _Frame({required this.children, this.onBack});
  final List<Widget> children;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 40,
            child: onBack == null
                ? null
                : Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed: onBack,
                      icon: const Icon(Icons.arrow_back),
                    ),
                  ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}

final class _PubkeyBox extends StatelessWidget {
  const _PubkeyBox({required this.publicKeyHex});
  final String publicKeyHex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            tooltip: AppLocalizations.of(context).onboardCopyPublicKey,
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: publicKeyHex));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    AppLocalizations.of(context).onboardPublicKeyCopied,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

final class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline,
            size: 20,
            color: theme.colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
