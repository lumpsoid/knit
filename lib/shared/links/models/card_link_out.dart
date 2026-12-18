import 'package:knit/shared/links/models/connected_entity_kind.dart';

/// One live link out of a card: what kind of node it points at, and which.
typedef CardLinkOut = ({ConnectedEntityKind targetKind, String targetId});
