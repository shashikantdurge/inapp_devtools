import 'analytics_profile_data.dart';

final Expando<String> _titleCache = Expando<String>();
final Expando<String> _titleLowerCache = Expando<String>();

/// Cached [AnalyticsProfileData.title].
///
/// Global-parameter titles call [Map.toString], so the value is stored after
/// the first read.
String analyticsTitle(AnalyticsProfileData data) {
  return _titleCache[data] ??= data.title;
}

/// Lower-case [analyticsTitle], cached for case-insensitive list search.
String analyticsTitleLowerCase(AnalyticsProfileData data) {
  return _titleLowerCache[data] ??= analyticsTitle(data).toLowerCase();
}
