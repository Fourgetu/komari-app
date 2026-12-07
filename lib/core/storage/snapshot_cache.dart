import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/komari_models.dart';

/// Cached telemetry snapshot for instant cold-start rendering.
class CachedClusterSnapshot {
  const CachedClusterSnapshot({
    required this.savedAt,
    required this.nodes,
    required this.statuses,
    this.publicInfo,
    this.serverVersion,
  });

  final DateTime savedAt;
  final List<NodeInfo> nodes;
  final Map<String, NodeStatus> statuses;
  final PublicSiteInfo? publicInfo;
  final String? serverVersion;
}

class SnapshotCache {
  SnapshotCache(this._prefs);

  final SharedPreferences _prefs;

  static String _key(String serverId) => 'komari_snapshot_$serverId';
  static String _ipGeoKey(String ip) => 'komari_ipgeo_v1_${ip.trim()}';
  static const _ipGeoPrefix = 'komari_ipgeo_v1_';
  static const _ratesKey = 'komari_fx_rates_usd';
  static const _ratesAtKey = 'komari_fx_rates_at';

  Future<void> saveSnapshot(
    String serverId, {
    required List<NodeInfo> nodes,
    required Map<String, NodeStatus> statuses,
    PublicSiteInfo? publicInfo,
    String? serverVersion,
  }) async {
    final payload = {
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'nodes': nodes.map((e) => e.toJson()).toList(),
      'statuses': statuses.map((k, v) => MapEntry(k, v.toJson())),
      if (publicInfo != null) 'publicInfo': publicInfo.toJson(),
      'serverVersion': ?serverVersion,
    };
    await _prefs.setString(_key(serverId), jsonEncode(payload));
  }

  CachedClusterSnapshot? loadSnapshot(String serverId) {
    final raw = _prefs.getString(_key(serverId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt =
          DateTime.tryParse(map['savedAt']?.toString() ?? '') ??
          DateTime.now().toUtc();
      final nodes = <NodeInfo>[];
      if (map['nodes'] is List) {
        for (final item in map['nodes'] as List) {
          if (item is Map) {
            nodes.add(NodeInfo.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      }
      final statuses = <String, NodeStatus>{};
      if (map['statuses'] is Map) {
        for (final entry in (map['statuses'] as Map).entries) {
          if (entry.value is Map) {
            statuses[entry.key.toString()] = NodeStatus.fromRpcJson(
              entry.key.toString(),
              Map<String, dynamic>.from(entry.value as Map),
            );
          }
        }
      }
      PublicSiteInfo? publicInfo;
      if (map['publicInfo'] is Map) {
        publicInfo = PublicSiteInfo.fromJson(
          Map<String, dynamic>.from(map['publicInfo'] as Map),
        );
      }
      return CachedClusterSnapshot(
        savedAt: savedAt,
        nodes: nodes,
        statuses: statuses,
        publicInfo: publicInfo,
        serverVersion: map['serverVersion']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSnapshot(String serverId) async {
    await _prefs.remove(_key(serverId));
  }

  Future<void> clearAllSnapshots() async {
    final keys = _prefs
        .getKeys()
        .where((k) => k.startsWith('komari_snapshot_'))
        .toList();
    for (final k in keys) {
      await _prefs.remove(k);
    }
  }

  Future<void> saveFxRates(Map<String, double> usdBaseRates) async {
    await _prefs.setString(_ratesKey, jsonEncode(usdBaseRates));
    await _prefs.setInt(_ratesAtKey, DateTime.now().millisecondsSinceEpoch);
  }

  Map<String, double>? loadFxRates({Duration maxAge = const Duration(hours: 24)}) {
    final raw = _prefs.getString(_ratesKey);
    final at = _prefs.getInt(_ratesAtKey);
    if (raw == null || at == null) return null;
    final age = DateTime.now().millisecondsSinceEpoch - at;
    if (age > maxAge.inMilliseconds) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveIpGeo(String ip, Map<String, dynamic> entry) async {
    await _prefs.setString(_ipGeoKey(ip), jsonEncode(entry));
  }

  Map<String, dynamic>? loadIpGeo(String ip) {
    final raw = _prefs.getString(_ipGeoKey(ip));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<int> clearIpGeoCache() async {
    final keys = _prefs
        .getKeys()
        .where((k) => k.startsWith(_ipGeoPrefix))
        .toList();
    for (final k in keys) {
      await _prefs.remove(k);
    }
    return keys.length;
  }
}
