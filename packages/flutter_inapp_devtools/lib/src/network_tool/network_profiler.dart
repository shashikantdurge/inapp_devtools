import 'package:flutter_inapp_devtools/src/network_tool/network_profile_summary.dart';
import 'package:rxdart/subjects.dart';

import 'network_profile_data.dart';

/// In-app dev tool for inspecting network calls from your app.
///
/// All the network calls are captured automatically and stored in memory. But they're not modified.
///
/// Currently supported clients: [HttpClient]
///
///See also:
/// * [NetworkTool] — dev tool that displays recorded entries.
/// * [HttpClient] — `dart:io` client used by application code.
abstract class NetworkProfiler {
  static NetworkProfiler? _instance;

  /// The instance of the [NetworkProfiler] used by [NetworkProfileData] to send the profile data.
  static NetworkProfiler get instance {
    if (_instance == null) {
      throw Exception(
        'NetworkProfiler not initialized. Call InAppDevTools.ensureInitialized() to initialize it.',
      );
    }
    return _instance!;
  }

  static set instance(NetworkProfiler? value) {
    _instance?.dispose();
    _instance = value;
  }

  static void ensureInitialized() {
    _instance ??= NetworkProfilerMemoryImpl();
  }

  /// Profiles the given [profileData] and adds it to the list of profile data.
  void profileData(NetworkProfileData profileData);

  /// Returns a stream of the profile data.
  Stream<List<NetworkProfileData>> getProfileDataStream();

  List<NetworkProfileData>? getProfileData();

  NetworkProfileSummary getNetworkProfileSummary();

  void clear();

  void dispose() {}
}

/// A memory implementation of the [NetworkProfiler] interface.
/// Stores the profile data in a list and emits a stream of the profile data.
class NetworkProfilerMemoryImpl implements NetworkProfiler {
  final BehaviorSubject<List<NetworkProfileData>> _profileDataSubject =
      BehaviorSubject<List<NetworkProfileData>>.seeded([]);

  final NetworkProfileSummary _networkProfileSummary = NetworkProfileSummary();

  @override
  void profileData(NetworkProfileData profileData) {
    _networkProfileSummary.process(profileData);
    final existingIndex = _profileDataSubject.value.lastIndexWhere(
      (data) => data == profileData,
    );
    if (existingIndex != -1) {
      _profileDataSubject.value[existingIndex] = profileData;
    } else {
      _profileDataSubject.value.add(profileData);
    }
    _profileDataSubject.add(_profileDataSubject.value);
  }

  @override
  Stream<List<NetworkProfileData>> getProfileDataStream() =>
      _profileDataSubject.stream;

  @override
  List<NetworkProfileData>? getProfileData() => _profileDataSubject.valueOrNull;

  @override
  NetworkProfileSummary getNetworkProfileSummary() => _networkProfileSummary;

  @override
  void clear() {
    _profileDataSubject.add([]);
  }

  @override
  void dispose() {
    _profileDataSubject.close();
  }
}
