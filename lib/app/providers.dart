import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../background/widget_sync.dart';
import '../core/network/komari_client.dart';
import '../core/network/realtime_controller.dart';
import '../core/network/rpc_models.dart';
import '../core/storage/secure_vault.dart';
import '../core/storage/snapshot_cache.dart';
import '../core/utils/currency_service.dart';
import '../core/utils/formatters.dart';
import '../core/utils/node_provider_service.dart';
import '../data/models/app_settings.dart';
import '../data/models/komari_models.dart';
import '../data/models/server_profile.dart';
import 'theme/sao_theme.dart';

// ---------------------------------------------------------------------------
// Core singletons (overridden in main.dart)
// ---------------------------------------------------------------------------

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider not overridden'),
);

final secureVaultProvider = Provider<SecureVault>((ref) => SecureVault());

final snapshotCacheProvider = Provider<SnapshotCache>(
  (ref) => SnapshotCache(ref.watch(sharedPreferencesProvider)),
);

final currencyServiceProvider = Provider<CurrencyService>(
  (ref) => CurrencyService(ref.watch(snapshotCacheProvider)),
);

final nodeProviderServiceProvider = Provider<NodeProviderService>(
  (ref) => NodeProviderService(ref.watch(snapshotCacheProvider)),
);

// ---------------------------------------------------------------------------
// App Settings
// ---------------------------------------------------------------------------

const kSettingsPrefsKey = 'komari_app_settings_v1';
const kServersPrefsKey = 'komari_servers_v1';
const kActiveServerPrefsKey = 'komari_active_server_v1';

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(kSettingsPrefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {}
    }
    return const AppSettings();
  }

  Future<void> update(AppSettings Function(AppSettings cur) transform) async {
    final next = transform(state);
    state = next;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(kSettingsPrefsKey, jsonEncode(next.toJson()));
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

// ---------------------------------------------------------------------------
// Multi-server profiles
// ---------------------------------------------------------------------------

class ServersState {
  const ServersState({
    required this.servers,
    required this.activeId,
  });

  final List<ServerProfile> servers;
  final String? activeId;

  ServerProfile? get activeServer {
    if (servers.isEmpty) return null;
    if (activeId != null) {
      for (final s in servers) {
        if (s.id == activeId) return s;
      }
    }
    return servers.first;
  }
}

class ServersNotifier extends Notifier<ServersState> {
  static const _uuid = Uuid();

  @override
  ServersState build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final raw = prefs.getString(kServersPrefsKey);
    final active = prefs.getString(kActiveServerPrefsKey);
    final list = <ServerProfile>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List;
        for (final item in decoded) {
          if (item is Map) {
            list.add(ServerProfile.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      } catch (_) {}
    }
    if (list.isEmpty) {
      return const ServersState(servers: [], activeId: null);
    }
    return ServersState(
      servers: list,
      activeId: active ?? list.first.id,
    );
  }

  Future<void> _persist(List<ServerProfile> list, String? activeId) async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(
      kServersPrefsKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    if (activeId != null) {
      await prefs.setString(kActiveServerPrefsKey, activeId);
    } else {
      await prefs.remove(kActiveServerPrefsKey);
    }
  }

  Future<ServerProfile> addServer({
    required String name,
    required String baseUrl,
    AuthMode authMode = AuthMode.guest,
    String? username,
    TransportMode transportMode = TransportMode.auto,
    String? apiKey,
    bool activate = true,
  }) async {
    final normalized = KomariFormatters.normalizeBaseUrl(baseUrl);
    final profile = ServerProfile(
      id: _uuid.v4(),
      name: name.trim().isEmpty ? Uri.tryParse(normalized)?.host ?? 'Komari' : name.trim(),
      baseUrl: normalized,
      authMode: authMode,
      username: username?.trim().isEmpty == true ? null : username?.trim(),
      transportMode: transportMode,
      createdAt: DateTime.now().toUtc(),
    );
    if (apiKey != null && apiKey.trim().isNotEmpty) {
      await ref.read(secureVaultProvider).writeApiKey(profile.id, apiKey);
    }
    final next = [...state.servers, profile];
    final nextActive = activate ? profile.id : state.activeId;
    state = ServersState(servers: next, activeId: nextActive);
    await _persist(next, nextActive);
    return profile;
  }

  Future<void> updateServer(
    ServerProfile updated, {
    String? newApiKey,
    bool clearSecrets = false,
  }) async {
    final vault = ref.read(secureVaultProvider);
    if (clearSecrets) {
      await vault.deleteAllForServer(updated.id);
    } else if (newApiKey != null) {
      await vault.writeApiKey(updated.id, newApiKey);
    }
    final next = [
      for (final s in state.servers) s.id == updated.id ? updated : s,
    ];
    state = ServersState(servers: next, activeId: state.activeId);
    await _persist(next, state.activeId);
  }

  Future<void> selectServer(String id) async {
    if (state.activeId == id) return;
    state = ServersState(servers: state.servers, activeId: id);
    await _persist(state.servers, id);
  }

  Future<void> deleteServer(String id) async {
    await ref.read(secureVaultProvider).deleteAllForServer(id);
    await ref.read(snapshotCacheProvider).clearSnapshot(id);
    final next = state.servers.where((s) => s.id != id).toList();
    final nextActive = state.activeId == id
        ? (next.isNotEmpty ? next.first.id : null)
        : state.activeId;
    state = ServersState(servers: next, activeId: nextActive);
    await _persist(next, nextActive);
  }
}

final serversProvider = NotifierProvider<ServersNotifier, ServersState>(
  ServersNotifier.new,
);

final activeServerProvider = Provider<ServerProfile?>(
  (ref) => ref.watch(serversProvider).activeServer,
);

final activeClientProvider = Provider<KomariClient?>((ref) {
  final server = ref.watch(activeServerProvider);
  if (server == null) return null;
  return KomariClient(
    profile: server,
    vault: ref.watch(secureVaultProvider),
  );
});

// ---------------------------------------------------------------------------
// FX currency rates
// ---------------------------------------------------------------------------

class FxRatesNotifier extends Notifier<Map<String, double>> {
  @override
  Map<String, double> build() {
    final cache = ref.watch(snapshotCacheProvider);
    final cached = cache.loadFxRates();
    unawaited(_refreshSilent());
    return cached != null
        ? {...CurrencyService.fallbackUsdRates, ...cached, 'USD': 1.0}
        : CurrencyService.fallbackUsdRates;
  }

  Future<void> _refreshSilent() async {
    final rates = await ref.read(currencyServiceProvider).getUsdRates();
    state = rates;
  }

  Future<void> refresh() async {
    state = await ref
        .read(currencyServiceProvider)
        .getUsdRates(forceRefresh: true);
  }
}

final fxRatesProvider = NotifierProvider<FxRatesNotifier, Map<String, double>>(
  FxRatesNotifier.new,
);

// ---------------------------------------------------------------------------
// Active cluster real-time telemetry state
// ---------------------------------------------------------------------------

class ClusterState {
  const ClusterState({
    this.serverId,
    this.publicInfo,
    this.me = UserMe.guest,
    this.serverVersion,
    this.nodes = const [],
    this.statuses = const {},
    this.todayTraffic = const {},
    this.netUpHistory = const [],
    this.netDownHistory = const [],
    this.transport = ActiveTransport.idle,
    this.isInitialLoading = false,
    this.isFromCache = false,
    this.needsAuth = false,
    this.errorMessage,
    this.lastUpdatedAt,
  });

  final String? serverId;
  final PublicSiteInfo? publicInfo;
  final UserMe me;
  final ServerVersion? serverVersion;
  final List<NodeInfo> nodes;
  final Map<String, NodeStatus> statuses;
  final Map<String, NodeDailyTraffic> todayTraffic;
  final List<double> netUpHistory;
  final List<double> netDownHistory;
  final ActiveTransport transport;
  final bool isInitialLoading;
  final bool isFromCache;
  final bool needsAuth;
  final String? errorMessage;
  final DateTime? lastUpdatedAt;

  List<NodeBundle> get bundles => [
    for (final n in nodes) NodeBundle(info: n, status: statuses[n.uuid]),
  ];

  int get totalCount => nodes.length;
  int get onlineCount => bundles.where((b) => b.isOnline).length;
  int get offlineCount => (totalCount - onlineCount).clamp(0, totalCount);

  double get onlineRatio => totalCount == 0 ? 1.0 : onlineCount / totalCount;

  double get avgCpu {
    final online = bundles.where((b) => b.isOnline).toList();
    if (online.isEmpty) return 0;
    return online.map((b) => b.cpu).reduce((a, b) => a + b) / online.length;
  }

  int get totalNetIn => bundles
      .where((b) => b.isOnline)
      .fold<int>(0, (acc, b) => acc + (b.status?.netIn ?? 0));

  int get totalNetOut => bundles
      .where((b) => b.isOnline)
      .fold<int>(0, (acc, b) => acc + (b.status?.netOut ?? 0));

  int get totalTodayUp =>
      todayTraffic.values.fold<int>(0, (acc, t) => acc + t.upBytes);
  int get totalTodayDown =>
      todayTraffic.values.fold<int>(0, (acc, t) => acc + t.downBytes);

  double get avgPingLoss {
    final losses = <double>[];
    for (final b in bundles) {
      if (!b.isOnline || b.status == null) continue;
      for (final p in b.status!.ping.values) {
        losses.add(p.loss);
      }
    }
    if (losses.isEmpty) return 0;
    return losses.reduce((a, b) => a + b) / losses.length;
  }

  /// Average 1h packet loss split across Telecom (CT), Unicom (CU), Mobile (CM).
  ({double ct, double cu, double cm}) get carrierLosses {
    final ct = <double>[];
    final cu = <double>[];
    final cm = <double>[];
    final all = <double>[];
    for (final b in bundles) {
      if (!b.isOnline || b.status == null) continue;
      for (final p in b.status!.ping.values) {
        all.add(p.loss);
        final lower = p.name.toLowerCase();
        if (lower.contains('电信') || lower.contains('ct') || lower.contains('telecom')) {
          ct.add(p.loss);
        } else if (lower.contains('联通') || lower.contains('cu') || lower.contains('unicom')) {
          cu.add(p.loss);
        } else if (lower.contains('移动') || lower.contains('cm') || lower.contains('mobile')) {
          cm.add(p.loss);
        }
      }
    }
    double avg(List<double> l, double fallback) =>
        l.isEmpty ? fallback : l.reduce((a, b) => a + b) / l.length;
    final overall = avg(all, 0);
    return (
      ct: avg(ct, overall),
      cu: avg(cu, overall),
      cm: avg(cm, overall),
    );
  }

  /// 6 bucket values (0..100) representing node CPU distribution for the HUD equalizer.
  List<double> get cpuEqualizerBars {
    final online = bundles.where((b) => b.isOnline).map((b) => b.cpu).toList();
    if (online.isEmpty) return const [8, 8, 8, 8, 8, 8];
    if (online.length <= 6) {
      return List<double>.generate(6, (i) => online[i % online.length]);
    }
    final out = <double>[];
    for (var i = 0; i < 6; i++) {
      final start = (i * online.length) ~/ 6;
      final end = (((i + 1) * online.length) ~/ 6).clamp(start + 1, online.length);
      final slice = online.sublist(start, end);
      out.add(slice.reduce((a, b) => a + b) / slice.length);
    }
    return out;
  }

  double get avgPingTail {
    final tails = <double>[];
    for (final b in bundles) {
      if (!b.isOnline || b.status == null) continue;
      for (final p in b.status!.ping.values) {
        if (p.tail > 0) tails.add(p.tail);
      }
    }
    if (tails.isEmpty) return 0;
    return tails.reduce((a, b) => a + b) / tails.length;
  }

  double get stabilityScore => KomariFormatters.computeStabilityScore(
    onlineRatio: onlineRatio,
    avgLossPercent: avgPingLoss,
    avgCpuPercent: avgCpu,
    avgTail: avgPingTail,
  );

  List<NodeBundle> expiringNodes(int warningDays) {
    final list = <NodeBundle>[];
    for (final b in bundles) {
      final d = b.expiryDays;
      if (d != null && d <= warningDays && d >= -30) {
        list.add(b);
      }
    }
    list.sort((a, b) => (a.expiryDays ?? 999).compareTo(b.expiryDays ?? 999));
    return list;
  }

  Map<String, int> get regionCounts {
    final counts = <String, int>{};
    for (final n in nodes) {
      final r = n.regionCode;
      counts[r] = (counts[r] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(entries);
  }

  ClusterState copyWith({
    String? serverId,
    PublicSiteInfo? publicInfo,
    UserMe? me,
    ServerVersion? serverVersion,
    List<NodeInfo>? nodes,
    Map<String, NodeStatus>? statuses,
    Map<String, NodeDailyTraffic>? todayTraffic,
    List<double>? netUpHistory,
    List<double>? netDownHistory,
    ActiveTransport? transport,
    bool? isInitialLoading,
    bool? isFromCache,
    bool? needsAuth,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastUpdatedAt,
  }) {
    return ClusterState(
      serverId: serverId ?? this.serverId,
      publicInfo: publicInfo ?? this.publicInfo,
      me: me ?? this.me,
      serverVersion: serverVersion ?? this.serverVersion,
      nodes: nodes ?? this.nodes,
      statuses: statuses ?? this.statuses,
      todayTraffic: todayTraffic ?? this.todayTraffic,
      netUpHistory: netUpHistory ?? this.netUpHistory,
      netDownHistory: netDownHistory ?? this.netDownHistory,
      transport: transport ?? this.transport,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isFromCache: isFromCache ?? this.isFromCache,
      needsAuth: needsAuth ?? this.needsAuth,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastUpdatedAt: lastUpdatedAt ?? this.lastUpdatedAt,
    );
  }
}

class ClusterNotifier extends Notifier<ClusterState> {
  RealtimeStreamController? _stream;
  DateTime? _lastCacheSave;
  DateTime? _lastTodayFetch;
  DateTime? _lastWidgetSync;
  int _generation = 0;

  @override
  ClusterState build() {
    final server = ref.watch(activeServerProvider);
    final refreshSeconds = ref.watch(
      settingsProvider.select((s) => s.refreshSeconds),
    );

    ref.onDispose(_disposeStream);

    if (server == null) {
      _disposeStream();
      return const ClusterState();
    }

    // Load instant snapshot if switching servers.
    final cache = ref.read(snapshotCacheProvider);
    final cached = cache.loadSnapshot(server.id);
    final gen = ++_generation;

    _disposeStream();
    Future.microtask(() => _bootstrap(server, refreshSeconds, gen));

    return ClusterState(
      serverId: server.id,
      publicInfo: cached?.publicInfo,
      serverVersion: cached?.serverVersion != null
          ? ServerVersion(version: cached!.serverVersion!)
          : null,
      nodes: cached?.nodes ?? const [],
      statuses: cached?.statuses ?? const {},
      isInitialLoading: cached == null,
      isFromCache: cached != null,
      lastUpdatedAt: cached?.savedAt,
    );
  }

  void _disposeStream() {
    _stream?.dispose();
    _stream = null;
  }

  void setAppForeground(bool foreground) {
    if (foreground) {
      _stream?.resume();
    } else {
      _stream?.pause();
    }
  }

  Future<void> refreshAll({bool includeTodayTraffic = true}) async {
    final server = ref.read(activeServerProvider);
    if (server == null) return;
    final refreshSeconds = ref.read(settingsProvider).refreshSeconds;
    final gen = ++_generation;
    _disposeStream();
    await _bootstrap(
      server,
      refreshSeconds,
      gen,
      forceTodayTraffic: includeTodayTraffic,
    );
  }

  Future<void> refreshNodesMetadata() async {
    final client = ref.read(activeClientProvider);
    if (client == null) return;
    try {
      final nodes = await client.getNodes();
      state = state.copyWith(nodes: nodes, clearError: true);
    } catch (_) {}
  }

  Future<void> _bootstrap(
    ServerProfile server,
    int refreshSeconds,
    int gen, {
    bool forceTodayTraffic = false,
  }) async {
    final client = KomariClient(
      profile: server,
      vault: ref.read(secureVaultProvider),
    );
    try {
      final publicInfo = await client.getPublicInfo();
      if (gen != _generation) return;

      final results = await Future.wait([
        client.getMe(),
        client.getVersion(),
      ]);
      if (gen != _generation) return;

      final me = results[0] as UserMe;
      final version = results[1] as ServerVersion?;

      // Persist discovered site title / version onto server profile without looping rebuilds.
      if (publicInfo.sitename.isNotEmpty &&
          (publicInfo.sitename != server.siteTitle ||
              version?.version != server.lastServerVersion ||
              publicInfo.privateSite != server.isPrivateSite)) {
        final updated = server.copyWith(
          siteTitle: publicInfo.sitename,
          lastServerVersion: version?.version ?? server.lastServerVersion,
          isPrivateSite: publicInfo.privateSite,
        );
        final list = ref.read(serversProvider).servers;
        final prefs = ref.read(sharedPreferencesProvider);
        unawaited(
          prefs.setString(
            kServersPrefsKey,
            jsonEncode(
              list
                  .map((s) => (s.id == updated.id ? updated : s).toJson())
                  .toList(),
            ),
          ),
        );
      }

      if (publicInfo.privateSite && !me.loggedIn) {
        state = state.copyWith(
          publicInfo: publicInfo,
          me: me,
          serverVersion: version,
          isInitialLoading: false,
          needsAuth: true,
          errorMessage: '该站点已开启私有模式，请登录后查看监控数据',
        );
        unawaited(
          _syncWidgets(
            server,
            state.copyWith(nodes: const [], statuses: const {}),
          ),
        );
        return;
      }

      final nodes = await client.getNodes();
      if (gen != _generation) return;

      Map<String, NodeStatus> statuses = state.statuses;
      try {
        statuses = await client.getNodesLatestStatus();
      } catch (_) {}
      if (gen != _generation) return;

      final now = DateTime.now();
      state = state.copyWith(
        publicInfo: publicInfo,
        me: me,
        serverVersion: version,
        nodes: nodes,
        statuses: statuses,
        isInitialLoading: false,
        isFromCache: false,
        needsAuth: false,
        clearError: true,
        lastUpdatedAt: now,
      );

      unawaited(_saveSnapshot(server.id, state));
      unawaited(_syncWidgets(server, state));

      final shouldFetchToday =
          forceTodayTraffic ||
          _lastTodayFetch == null ||
          now.difference(_lastTodayFetch!) > const Duration(minutes: 3);
      if (shouldFetchToday) {
        _lastTodayFetch = now;
        unawaited(_fetchTodayTraffic(client, gen));
      }

      _stream = RealtimeStreamController(
        client: client,
        interval: Duration(seconds: refreshSeconds.clamp(1, 60)),
        onTransportChanged: (t) {
          if (gen != _generation) return;
          if (state.transport != t) {
            state = state.copyWith(transport: t);
          }
        },
        onData: (nextStatuses) {
          if (gen != _generation) return;
          final merged = {...state.statuses, ...nextStatuses};
          final upSum = merged.values
              .where((s) => s.online)
              .fold<int>(0, (acc, s) => acc + s.netOut)
              .toDouble();
          final downSum = merged.values
              .where((s) => s.online)
              .fold<int>(0, (acc, s) => acc + s.netIn)
              .toDouble();
          final nextUp = [...state.netUpHistory, upSum];
          final nextDown = [...state.netDownHistory, downSum];
          if (nextUp.length > 16) nextUp.removeAt(0);
          if (nextDown.length > 16) nextDown.removeAt(0);
          state = state.copyWith(
            statuses: merged,
            netUpHistory: nextUp,
            netDownHistory: nextDown,
            isFromCache: false,
            clearError: true,
            lastUpdatedAt: DateTime.now(),
          );
          _maybePersistAndSync(server, state);
        },
        onError: (err) {
          if (gen != _generation) return;
          if (err is KomariException && err.isAuthFailure) {
            state = state.copyWith(
              needsAuth: true,
              errorMessage: err.message,
            );
          } else {
            state = state.copyWith(
              errorMessage: err is KomariException ? err.message : '实时刷新失败，正在重试…',
            );
          }
        },
      )..start();
    } on KomariException catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(
        isInitialLoading: false,
        needsAuth: e.isAuthFailure,
        errorMessage: e.message,
      );
    } catch (e) {
      if (gen != _generation) return;
      state = state.copyWith(
        isInitialLoading: false,
        errorMessage: '加载失败：$e',
      );
    }
  }

  Future<void> _fetchTodayTraffic(KomariClient client, int gen) async {
    final map = await client.getTodayTrafficSummary();
    if (gen != _generation || map.isEmpty) return;
    state = state.copyWith(todayTraffic: map);
  }

  void _maybePersistAndSync(ServerProfile server, ClusterState s) {
    final now = DateTime.now();
    if (_lastCacheSave == null ||
        now.difference(_lastCacheSave!) > const Duration(seconds: 20)) {
      _lastCacheSave = now;
      unawaited(_saveSnapshot(server.id, s));
    }
    if (_lastWidgetSync == null ||
        now.difference(_lastWidgetSync!) > const Duration(seconds: 30)) {
      _lastWidgetSync = now;
      unawaited(_syncWidgets(server, s));
    }
  }

  Future<void> _saveSnapshot(String serverId, ClusterState s) async {
    try {
      await ref.read(snapshotCacheProvider).saveSnapshot(
        serverId,
        nodes: s.nodes,
        statuses: s.statuses,
        publicInfo: s.publicInfo,
        serverVersion: s.serverVersion?.version,
      );
    } catch (e) {
      debugPrint('Snapshot save failed: $e');
    }
  }

  Future<void> _syncWidgets(ServerProfile server, ClusterState s) async {
    try {
      final settings = ref.read(settingsProvider);
      await KomariWidgetSync.syncClusterAndNode(
        server: server,
        cluster: s,
        settings: settings,
      );
    } catch (e) {
      debugPrint('Widget sync skipped: $e');
    }
  }
}

final clusterProvider = NotifierProvider<ClusterNotifier, ClusterState>(
  ClusterNotifier.new,
);

/// Active visual skin resolved from user selection + optional `/api/public` auto-match.
final resolvedSkinProvider = Provider<AppSkin>((ref) {
  final settings = ref.watch(settingsProvider);
  if (!settings.autoMatchServerTheme) return settings.skin;
  final serverTheme = ref.watch(
    clusterProvider.select((s) => s.publicInfo?.theme),
  );
  return AppSkin.matchServerTheme(serverTheme, fallback: settings.skin);
});

// ---------------------------------------------------------------------------
// Node list filter & sort state
// ---------------------------------------------------------------------------

enum NodeSortField {
  weight,
  name,
  cpu,
  ram,
  speed,
  traffic,
  latency,
  expiry;

  String get label => switch (this) {
    NodeSortField.weight => '默认权重',
    NodeSortField.name => '名称',
    NodeSortField.cpu => 'CPU 占用',
    NodeSortField.ram => '内存占用',
    NodeSortField.speed => '实时网速',
    NodeSortField.traffic => '流量占比',
    NodeSortField.latency => '平均延迟',
    NodeSortField.expiry => '到期时间',
  };
}

enum OnlineFilter { all, online, offline }

class NodeFilterState {
  const NodeFilterState({
    this.region = 'ALL',
    this.onlineFilter = OnlineFilter.all,
    this.search = '',
    this.sortField = NodeSortField.weight,
    this.ascending = true,
  });

  final String region;
  final OnlineFilter onlineFilter;
  final String search;
  final NodeSortField sortField;
  final bool ascending;

  NodeFilterState copyWith({
    String? region,
    OnlineFilter? onlineFilter,
    String? search,
    NodeSortField? sortField,
    bool? ascending,
  }) => NodeFilterState(
    region: region ?? this.region,
    onlineFilter: onlineFilter ?? this.onlineFilter,
    search: search ?? this.search,
    sortField: sortField ?? this.sortField,
    ascending: ascending ?? this.ascending,
  );
}

class NodeFilterNotifier extends Notifier<NodeFilterState> {
  @override
  NodeFilterState build() => const NodeFilterState();

  void setRegion(String r) => state = state.copyWith(region: r);
  void setOnline(OnlineFilter f) => state = state.copyWith(onlineFilter: f);
  void setSearch(String q) => state = state.copyWith(search: q);
  void setSort(NodeSortField field, {bool? ascending}) {
    if (ascending != null) {
      state = state.copyWith(sortField: field, ascending: ascending);
    } else if (state.sortField == field) {
      state = state.copyWith(ascending: !state.ascending);
    } else {
      final defaultAsc =
          field == NodeSortField.weight ||
          field == NodeSortField.name ||
          field == NodeSortField.latency ||
          field == NodeSortField.expiry;
      state = state.copyWith(sortField: field, ascending: defaultAsc);
    }
  }

  void reset() => state = const NodeFilterState();
}

final nodeFilterProvider =
    NotifierProvider<NodeFilterNotifier, NodeFilterState>(
      NodeFilterNotifier.new,
    );

final filteredNodesProvider = Provider<List<NodeBundle>>((ref) {
  final cluster = ref.watch(clusterProvider);
  final filter = ref.watch(nodeFilterProvider);
  final q = filter.search.trim().toLowerCase();

  var list = cluster.bundles.where((b) {
    if (filter.region != 'ALL' && b.info.regionCode != filter.region) {
      return false;
    }
    if (filter.onlineFilter == OnlineFilter.online && !b.isOnline) {
      return false;
    }
    if (filter.onlineFilter == OnlineFilter.offline && b.isOnline) {
      return false;
    }
    if (q.isNotEmpty) {
      final match =
          b.info.name.toLowerCase().contains(q) ||
          b.info.regionCode.toLowerCase().contains(q) ||
          b.info.group.toLowerCase().contains(q) ||
          b.info.os.toLowerCase().contains(q) ||
          b.info.tags.toLowerCase().contains(q);
      if (!match) return false;
    }
    return true;
  }).toList();

  int compare(NodeBundle a, NodeBundle b) {
    switch (filter.sortField) {
      case NodeSortField.weight:
        final w = a.info.weight.compareTo(b.info.weight);
        return w != 0 ? w : a.info.name.toLowerCase().compareTo(b.info.name.toLowerCase());
      case NodeSortField.name:
        return a.info.name.toLowerCase().compareTo(b.info.name.toLowerCase());
      case NodeSortField.cpu:
        return a.cpu.compareTo(b.cpu);
      case NodeSortField.ram:
        return a.ramPct.compareTo(b.ramPct);
      case NodeSortField.speed:
        final sa = (a.status?.netIn ?? 0) + (a.status?.netOut ?? 0);
        final sb = (b.status?.netIn ?? 0) + (b.status?.netOut ?? 0);
        return sa.compareTo(sb);
      case NodeSortField.traffic:
        return a.trafficPct.compareTo(b.trafficPct);
      case NodeSortField.latency:
        final la = a.status?.avgPingLatency ?? 999999;
        final lb = b.status?.avgPingLatency ?? 999999;
        final ea = la < 0 ? 999999 : la;
        final eb = lb < 0 ? 999999 : lb;
        return ea.compareTo(eb);
      case NodeSortField.expiry:
        final da = a.expiryDays ?? 999999;
        final db = b.expiryDays ?? 999999;
        return da.compareTo(db);
    }
  }

  list.sort((a, b) => filter.ascending ? compare(a, b) : compare(b, a));
  return list;
});
