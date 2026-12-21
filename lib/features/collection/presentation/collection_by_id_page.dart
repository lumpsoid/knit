import 'package:flutter/material.dart';
import 'package:knit/features/collection/presentation/collection_page.dart';
import 'package:knit/features/collection/presentation/collection_route_args.dart';

/// The Collection page for a collection opened by path (`CollectionRoute`):
/// writes [collectionId] and [focusCardId] into the carrier the page reads on
/// entry, then shows it. A bridge until the Collection reads its own id
/// (vc-arch 18), so migrated pages reach it by path.
final class CollectionByIdPage extends StatefulWidget {
  const CollectionByIdPage({
    super.key,
    required this.collectionId,
    this.focusCardId,
    required this.routeArgs,
  });

  final String collectionId;
  final String? focusCardId;
  final CollectionRouteArgsWriter routeArgs;

  @override
  State<CollectionByIdPage> createState() => _CollectionByIdPageState();
}

final class _CollectionByIdPageState extends State<CollectionByIdPage> {
  @override
  void initState() {
    super.initState();
    // Before the page's own initState reads the carrier.
    widget.routeArgs.open(widget.collectionId, focusCardId: widget.focusCardId);
  }

  @override
  Widget build(BuildContext context) => const CollectionPage();
}
