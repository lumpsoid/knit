import 'package:knit/features/search/models/search_field.dart';

/// One text a document can be found by, tagged with the [field] it came from.
final class SearchText {
  const SearchText(this.field, this.text);

  final SearchField field;
  final String text;
}
