import 'package:logging/logging.dart';

final Expando<String> _titleCache = Expando<String>();
final Expando<String> _titleLowerCache = Expando<String>();

/// Title shown for [record] in the Logging list.
///
/// Cached on the record so search and rebuilds do not recompute it.
String logRecordTitle(LogRecord record) {
  final cached = _titleCache[record];
  if (cached != null) return cached;
  final title = record.message == record.error.toString()
      ? record.error.runtimeType.toString()
      : record.message;
  _titleCache[record] = title;
  return title;
}

/// Lower-case [logRecordTitle], cached for case-insensitive list search.
String logRecordTitleLowerCase(LogRecord record) {
  final cached = _titleLowerCache[record];
  if (cached != null) return cached;
  final title = logRecordTitle(record).toLowerCase();
  _titleLowerCache[record] = title;
  return title;
}
