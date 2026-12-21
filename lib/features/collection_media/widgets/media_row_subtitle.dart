import 'package:flutter/material.dart';

/// A media row's subtitle: the caption (if any) above the [meta] line.
Widget mediaRowSubtitle(String? caption, String meta) => caption == null
    ? Text(meta)
    : Text('$caption\n$meta', maxLines: 3, overflow: TextOverflow.ellipsis);
