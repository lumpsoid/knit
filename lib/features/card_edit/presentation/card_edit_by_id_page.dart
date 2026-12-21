import 'package:flutter/material.dart';
import 'package:knit/core/result.dart';
import 'package:knit/features/card_edit/domain/card_edit_target_failure.dart';
import 'package:knit/features/card_edit/infra/card_edit_target_repository.dart';
import 'package:knit/features/card_edit/presentation/card_edit_page.dart';
import 'package:knit/features/card_edit/presentation/card_edit_route_args.dart';
import 'package:knit/l10n/app_localizations.dart';

/// The Card Edit page for a card opened by id (`CardEditRoute`): reads the
/// card, then shows [CardEditPage] on it. A bridge until Card Edit reads its
/// own card (vc-arch 17), so that pages other than the Collection reach it by
/// path instead of through its carrier.
class CardEditByIdPage extends StatefulWidget {
  const CardEditByIdPage({
    super.key,
    required this.cardId,
    required this.targets,
  });

  final String cardId;
  final CardEditTargetRepository targets;

  @override
  State<CardEditByIdPage> createState() => _CardEditByIdPageState();
}

class _CardEditByIdPageState extends State<CardEditByIdPage> {
  late final Future<Result<CardEditRouteArgs, CardEditTargetFailure>> _target =
      widget.targets.read(widget.cardId);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _target,
    builder: (context, snapshot) => switch (snapshot.data) {
      null => const _Message(child: CircularProgressIndicator()),
      Ok(:final value) => CardEditPage(args: value),
      Err(:final failure) => _Message(
        child: Text(switch (failure) {
          CardEditTargetFailure.missing => AppLocalizations.of(
            context,
          ).cardEditGone,
          CardEditTargetFailure.storage => AppLocalizations.of(
            context,
          ).cardEditLoadFailed,
        }),
      ),
    },
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).cardEditTitle)),
    body: Center(child: child),
  );
}
