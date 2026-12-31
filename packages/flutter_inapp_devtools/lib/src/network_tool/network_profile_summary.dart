import 'dart:collection';

import 'package:flutter_inapp_devtools/src/network_tool/network_profile_data.dart';

class NetworkProfileSummary {
  final Map<String?, int> _contentTypesResponseCount = {};

  Map<String?, int> get contentTypesResponseCount =>
      UnmodifiableMapView(_contentTypesResponseCount);

  void process(NetworkProfileData profileData) {
    if (profileData.response.headers?['content-type']?.firstOrNull
        case final contentType?
        when !profileData.summary._isResponseContentTypeTracked) {
      _contentTypesResponseCount[contentType] =
          (_contentTypesResponseCount[contentType] ?? 0) + 1;
      profileData.summary._isResponseContentTypeTracked = true;
    }
  }
}

final class NetworkProfileDataSummary {
  bool _isResponseContentTypeTracked = false;
}
