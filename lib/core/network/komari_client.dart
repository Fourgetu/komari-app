import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../../data/models/komari_models.dart';
import '../../data/models/server_profile.dart';
import '../storage/secure_vault.dart';
import '../utils/formatters.dart';
import 'rpc_models.dart';

/// Unified Komari API client targeting both JSON-RPC 2.0 (`POST /api/rpc2`)
/// and REST compatibility routes (`/api/*`), supporting Guest, Session Cookie
/// (password + 2FA), and `Authorization: Bearer <api_key>` authentication.
class KomariClient {
  KomariClient({
    required this.profile,
    required this.vault,
    Dio? dio,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: KomariFormatters.normalizeBaseUrl(profile.baseUrl),
               connectTimeout: const Duration(seconds: 12),
               receiveTimeout: const Duration(seconds: 20),
               sendTimeout: const Duration(seconds: 15),
               headers: const {
                 'Accept': 'application/json',
                 'Content-Type': 'application/json',
                 'User-Agent': 'KomariFlutter/1.0',
               },
               validateStatus: (status) => status != null && status < 600,
             ),
           );

  final ServerProfile profile;
  final SecureVault vault;
  final Dio _dio;
  int _nextRpcId = 1;

  String get baseUrl => KomariFormatters.normalizeBaseUrl(profile.baseUrl);

  Future<Map<String, String>> buildAuthHeaders({String? twoFactorCode}) async {
    final headers = <String, String>{};
    if (profile.authMode == AuthMode.apiKey) {
      final apiKey = await vault.readApiKey(profile.id);
      if (apiKey != null && apiKey.isNotEmpty) {
        headers['Authorization'] = 'Bearer $apiKey';
      }
    } else if (profile.authMode == AuthMode.password) {
      final session = await vault.readSessionToken(profile.id);
      if (session != null && session.isNotEmpty) {
        headers['Cookie'] = 'session_token=$session';
      }
    }
    final code = twoFactorCode?.trim() ?? '';
    if (code.isNotEmpty) {
      headers['X-2FA-Code'] = code;
    }
    return headers;
  }

  /// Extracts `session_token` from `Set-Cookie` headers when returned by server.
  String? extractSessionCookie(Headers headers) {
    final cookies = headers['set-cookie'];
    if (cookies == null) return null;
    for (final raw in cookies) {
      final match = RegExp(r'session_token=([^;]+)').firstMatch(raw);
      if (match != null) {
        final val = match.group(1)?.trim() ?? '';
        if (val.isNotEmpty) return val;
      }
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // Low-level JSON-RPC 2.0 & REST helpers
  // -------------------------------------------------------------------------

  Future<dynamic> rpcCall(
    String method, {
    dynamic params,
    String? twoFactorCode,
  }) async {
    final authHeaders = await buildAuthHeaders(twoFactorCode: twoFactorCode);
    final reqId = _nextRpcId++;
    dynamic bodyParams = params;
    if (twoFactorCode != null &&
        twoFactorCode.trim().isNotEmpty &&
        params is Map<String, dynamic>) {
      bodyParams = {...params, '2fa_code': twoFactorCode.trim()};
    }

    final req = JsonRpcRequest(id: reqId, method: method, params: bodyParams);
    try {
      final response = await _dio.post<dynamic>(
        '/api/rpc2',
        data: req.toJson(),
        options: Options(headers: authHeaders),
      );
      final data = _decodeBody(response.data);
      if (response.statusCode == 404 || response.statusCode == 405) {
        throw KomariException(
          kind: KomariErrorKind.methodNotFound,
          message: 'RPC2 endpoint unavailable',
          httpStatus: response.statusCode,
        );
      }
      if (response.statusCode != null && response.statusCode! >= 400) {
        final msg = _extractErrorMessage(data) ?? 'HTTP ${response.statusCode}';
        throw KomariException.fromMessage(msg, httpStatus: response.statusCode);
      }
      if (data is Map<String, dynamic>) {
        final rpcResp = JsonRpcResponse.fromJson(data);
        if (rpcResp.hasError) {
          throw KomariException.fromMessage(
            rpcResp.errorMessage ?? 'RPC error',
            code: rpcResp.errorCode,
            httpStatus: response.statusCode,
          );
        }
        return rpcResp.result;
      }
      throw const KomariException(
        kind: KomariErrorKind.invalidResponse,
        message: '服务器返回了非预期的数据格式',
      );
    } on KomariException {
      rethrow;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  /// Sends a single HTTP batch request to `POST /api/rpc2`.
  Future<List<JsonRpcResponse>> rpcBatch(List<({String method, dynamic params})> calls) async {
    if (calls.isEmpty) return const [];
    final authHeaders = await buildAuthHeaders();
    final requests = [
      for (final c in calls)
        JsonRpcRequest(id: _nextRpcId++, method: c.method, params: c.params).toJson(),
    ];
    try {
      final response = await _dio.post<dynamic>(
        '/api/rpc2',
        data: requests,
        options: Options(headers: authHeaders),
      );
      final data = _decodeBody(response.data);
      if (response.statusCode != null && response.statusCode! >= 400) {
        final msg = _extractErrorMessage(data) ?? 'HTTP ${response.statusCode}';
        throw KomariException.fromMessage(msg, httpStatus: response.statusCode);
      }
      if (data is List) {
        final byId = <dynamic, JsonRpcResponse>{};
        for (final item in data) {
          if (item is Map) {
            final parsed = JsonRpcResponse.fromJson(Map<String, dynamic>.from(item));
            byId[parsed.id] = parsed;
          }
        }
        return [
          for (final r in requests)
            byId[r['id']] ??
                JsonRpcResponse(
                  id: r['id'],
                  errorCode: -32603,
                  errorMessage: 'Missing batch response',
                ),
        ];
      }
      throw const KomariException(
        kind: KomariErrorKind.invalidResponse,
        message: '批量 RPC 响应格式异常',
      );
    } on KomariException {
      rethrow;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> restGet(
    String path, {
    Map<String, dynamic>? query,
    String? twoFactorCode,
    bool unwrapStandard = true,
  }) async {
    final authHeaders = await buildAuthHeaders(twoFactorCode: twoFactorCode);
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: query,
        options: Options(headers: authHeaders),
      );
      return _handleRestResponse(response, unwrapStandard: unwrapStandard);
    } on KomariException {
      rethrow;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<dynamic> restPost(
    String path, {
    dynamic data,
    String? twoFactorCode,
    bool unwrapStandard = true,
  }) async {
    final authHeaders = await buildAuthHeaders(twoFactorCode: twoFactorCode);
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        options: Options(headers: authHeaders),
      );
      return _handleRestResponse(response, unwrapStandard: unwrapStandard);
    } on KomariException {
      rethrow;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  dynamic _handleRestResponse(
    Response<dynamic> response, {
    required bool unwrapStandard,
  }) {
    final body = _decodeBody(response.data);
    final status = response.statusCode ?? 500;
    if (status >= 400) {
      final msg = _extractErrorMessage(body) ?? 'HTTP $status';
      throw KomariException.fromMessage(msg, httpStatus: status);
    }
    if (body is Map<String, dynamic>) {
      if (body['status'] == 'error') {
        final msg = (body['message'] ?? body['error'] ?? '请求失败').toString();
        throw KomariException.fromMessage(msg, httpStatus: status);
      }
      if (unwrapStandard && body.containsKey('status') && body.containsKey('data')) {
        return body['data'];
      }
    }
    return body;
  }

  dynamic _decodeBody(dynamic raw) {
    if (raw is String) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) return null;
      try {
        return jsonDecode(trimmed);
      } catch (_) {
        return raw;
      }
    }
    return raw;
  }

  String? _extractErrorMessage(dynamic data) {
    if (data is Map) {
      if (data['error'] is Map && (data['error'] as Map)['message'] != null) {
        return (data['error'] as Map)['message'].toString();
      }
      if (data['message'] != null) return data['message'].toString();
      if (data['error'] != null) return data['error'].toString();
    }
    return null;
  }

  KomariException _mapDioError(DioException e) {
    final status = e.response?.statusCode;
    final body = _decodeBody(e.response?.data);
    if (status != null) {
      final msg = _extractErrorMessage(body) ?? 'HTTP $status';
      return KomariException.fromMessage(msg, httpStatus: status);
    }
    final msg = switch (e.type) {
      DioExceptionType.connectionTimeout => '连接超时，请检查服务器地址与网络',
      DioExceptionType.receiveTimeout => '服务器响应超时',
      DioExceptionType.sendTimeout => '请求发送超时',
      DioExceptionType.badCertificate => 'SSL 证书校验失败',
      DioExceptionType.connectionError => '无法连接到服务器，请检查域名或网络',
      _ => e.message ?? '网络请求失败',
    };
    return KomariException(kind: KomariErrorKind.network, message: msg);
  }

  // -------------------------------------------------------------------------
  // Auth APIs
  // -------------------------------------------------------------------------

  /// Logs in via `POST /api/login` and saves returned `session_token` securely.
  Future<String> loginWithPassword({
    required String username,
    required String password,
    String twoFactorCode = '',
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/api/login',
        data: {
          'username': username.trim(),
          'password': password,
          if (twoFactorCode.trim().isNotEmpty) '2fa_code': twoFactorCode.trim(),
        },
      );
      final body = _decodeBody(response.data);
      final status = response.statusCode ?? 500;
      if (status >= 400 || (body is Map && body['status'] == 'error')) {
        final msg = _extractErrorMessage(body) ?? '登录失败 (HTTP $status)';
        throw KomariException.fromMessage(msg, httpStatus: status);
      }

      // Extract token from both JSON body (`data.set-cookie.session_token`) and Set-Cookie header.
      String? token = extractSessionCookie(response.headers);
      if (token == null && body is Map) {
        final data = body['data'];
        if (data is Map) {
          final sc = data['set-cookie'];
          if (sc is Map && sc['session_token'] != null) {
            token = sc['session_token'].toString();
          } else if (data['session_token'] != null) {
            token = data['session_token'].toString();
          }
        }
      }
      if (token == null || token.isEmpty) {
        throw const KomariException(
          kind: KomariErrorKind.invalidResponse,
          message: '登录成功但未收到 session_token',
        );
      }
      await vault.writeSessionToken(profile.id, token);
      return token;
    } on KomariException {
      rethrow;
    } on DioException catch (e) {
      throw _mapDioError(e);
    }
  }

  Future<void> logout() async {
    try {
      final authHeaders = await buildAuthHeaders();
      await _dio.get<dynamic>(
        '/api/logout',
        options: Options(headers: authHeaders, followRedirects: false),
      );
    } catch (_) {
      // Best-effort remote revoke; always clear local session.
    }
    await vault.writeSessionToken(profile.id, null);
  }

  // -------------------------------------------------------------------------
  // Phase 1: Public / Common Monitoring APIs (RPC2 + REST fallback)
  // -------------------------------------------------------------------------

  Future<PublicSiteInfo> getPublicInfo() async {
    try {
      final res = await restGet('/api/public');
      if (res is Map) {
        return PublicSiteInfo.fromJson(Map<String, dynamic>.from(res));
      }
    } on KomariException catch (e) {
      if (e.isAuthFailure) rethrow;
    }
    final res = await rpcCall('common:getPublicInfo');
    if (res is Map) {
      return PublicSiteInfo.fromJson(Map<String, dynamic>.from(res));
    }
    return const PublicSiteInfo(
      sitename: 'Komari',
      description: '',
      privateSite: false,
      theme: 'default',
      oauthEnabled: false,
      disablePasswordLogin: false,
    );
  }

  Future<UserMe> getMe() async {
    try {
      final res = await rpcCall('common:getMe');
      if (res is Map) {
        return UserMe.fromJson(Map<String, dynamic>.from(res));
      }
    } on KomariException catch (e) {
      if (e.kind == KomariErrorKind.network) rethrow;
    }
    try {
      final res = await restGet('/api/me', unwrapStandard: false);
      if (res is Map) {
        final m = Map<String, dynamic>.from(res);
        if (m['data'] is Map) {
          return UserMe.fromJson(Map<String, dynamic>.from(m['data'] as Map));
        }
        return UserMe.fromJson(m);
      }
    } catch (_) {
      // Fallback to guest
    }
    return UserMe.guest;
  }

  Future<ServerVersion?> getVersion() async {
    try {
      final res = await restGet('/api/version');
      if (res is Map) {
        return ServerVersion.fromJson(Map<String, dynamic>.from(res));
      }
    } catch (_) {
      // ignore and try RPC2
    }
    try {
      final res = await rpcCall('common:getVersion');
      if (res is Map) {
        return ServerVersion.fromJson(Map<String, dynamic>.from(res));
      }
    } catch (_) {
      // Older Komari versions may not expose version
    }
    return null;
  }

  /// Fetches all visible nodes; accepts both RPC2 map and REST array shapes.
  Future<List<NodeInfo>> getNodes() async {
    try {
      final res = await rpcCall('common:getNodes');
      return _parseNodeCollection(res);
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet('/api/nodes');
    return _parseNodeCollection(res);
  }

  static List<NodeInfo> _parseNodeCollection(dynamic raw) {
    final list = <NodeInfo>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          list.add(NodeInfo.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    } else if (raw is Map) {
      for (final entry in raw.entries) {
        if (entry.value is Map) {
          list.add(
            NodeInfo.fromJson(
              Map<String, dynamic>.from(entry.value as Map),
              fallbackUuid: entry.key.toString(),
            ),
          );
        }
      }
    }
    return list;
  }

  /// Fetches latest status snapshot (including 1h cached per-node `ping` stats).
  Future<Map<String, NodeStatus>> getNodesLatestStatus({
    List<String>? uuids,
  }) async {
    final params =
        (uuids != null && uuids.isNotEmpty) ? {'uuids': uuids} : null;
    final res = await rpcCall('common:getNodesLatestStatus', params: params);
    final out = <String, NodeStatus>{};
    if (res is Map) {
      for (final entry in res.entries) {
        if (entry.value is Map) {
          final id = entry.key.toString();
          out[id] = NodeStatus.fromRpcJson(
            id,
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }
    return out;
  }

  /// Fetches short-horizon high-frequency recent records for live detail chart.
  Future<List<LoadRecord>> getNodeRecentStatus(String uuid) async {
    try {
      final res = await rpcCall(
        'common:getNodeRecentStatus',
        params: {'uuid': uuid},
      );
      return _parseLoadList(res, uuid);
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet('/api/recent/$uuid');
    return _parseLoadList(res, uuid);
  }

  /// Fetches historical load records (`hours` or explicit `start`..`end`).
  Future<List<LoadRecord>> getLoadRecords({
    required String uuid,
    int? hours,
    DateTime? start,
    DateTime? end,
    String loadType = 'all',
    int maxCount = 600,
  }) async {
    final params = <String, dynamic>{
      'type': 'load',
      'uuid': uuid,
      'load_type': loadType,
      'maxCount': maxCount,
      'hours': ?hours,
      if (start != null) 'start': start.toUtc().toIso8601String(),
      if (end != null) 'end': end.toUtc().toIso8601String(),
    };
    try {
      final res = await rpcCall('common:getRecords', params: params);
      return _parseLoadList(res, uuid);
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet(
      '/api/records/load',
      query: {
        'uuid': uuid,
        'hours': hours ?? 4,
        if (loadType != 'all') 'load_type': loadType,
      },
    );
    return _parseLoadList(res, uuid);
  }

  /// Fetches since-local-midnight load records for computing today's traffic & peaks.
  Future<Map<String, NodeDailyTraffic>> getTodayTrafficSummary({
    String? uuid,
  }) async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);
    final params = <String, dynamic>{
      'type': 'load',
      if (uuid != null && uuid.isNotEmpty) 'uuid': uuid,
      'start': midnight.toUtc().toIso8601String(),
      'end': now.toUtc().toIso8601String(),
      'load_type': 'network',
      'maxCount': uuid != null ? 1000 : 3000,
    };
    try {
      final res = await rpcCall('common:getRecords', params: params);
      final out = <String, NodeDailyTraffic>{};
      if (res is Map && res['records'] is Map) {
        for (final entry in (res['records'] as Map).entries) {
          final id = entry.key.toString();
          if (entry.value is List) {
            final recs = (entry.value as List)
                .whereType<Map>()
                .map(
                  (m) => LoadRecord.fromJson(
                    Map<String, dynamic>.from(m),
                    clientId: id,
                  ),
                )
                .toList();
            out[id] = NodeDailyTraffic.fromRecords(recs);
          }
        }
      } else if (uuid != null && uuid.isNotEmpty) {
        final recs = _parseLoadList(res, uuid);
        out[uuid] = NodeDailyTraffic.fromRecords(recs);
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// Fetches ping latency & loss records + task summaries for a node.
  Future<PingRecordsResponse> getPingRecords({
    required String uuid,
    int hours = 4,
    int taskId = -1,
    int maxCount = 2400,
  }) async {
    try {
      final res = await rpcCall(
        'common:getRecords',
        params: {
          'type': 'ping',
          'uuid': uuid,
          'hours': hours,
          'task_id': taskId,
          'maxCount': maxCount,
        },
      );
      return _parsePingResponse(res);
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet(
      '/api/records/ping',
      query: {
        'uuid': uuid,
        'hours': hours,
        if (taskId > 0) 'task_id': taskId,
      },
    );
    return _parsePingResponse(res);
  }

  static List<LoadRecord> _parseLoadList(dynamic raw, String uuid) {
    final records = <LoadRecord>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          records.add(
            LoadRecord.fromJson(Map<String, dynamic>.from(item), clientId: uuid),
          );
        }
      }
    } else if (raw is Map) {
      final inner = raw['records'];
      if (inner is List) {
        for (final item in inner) {
          if (item is Map) {
            records.add(
              LoadRecord.fromJson(Map<String, dynamic>.from(item), clientId: uuid),
            );
          }
        }
      } else if (inner is Map) {
        final nodeList = inner[uuid] ?? (inner.values.isNotEmpty ? inner.values.first : null);
        if (nodeList is List) {
          for (final item in nodeList) {
            if (item is Map) {
              records.add(
                LoadRecord.fromJson(
                  Map<String, dynamic>.from(item),
                  clientId: uuid,
                ),
              );
            }
          }
        }
      }
    }
    records.sort((a, b) => a.time.compareTo(b.time));
    return records;
  }

  static PingRecordsResponse _parsePingResponse(dynamic raw) {
    if (raw is! Map) {
      return const PingRecordsResponse(records: [], tasks: []);
    }
    final recs = <PingRecord>[];
    if (raw['records'] is List) {
      for (final item in raw['records'] as List) {
        if (item is Map) {
          recs.add(PingRecord.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    recs.sort((a, b) => a.time.compareTo(b.time));

    final tasks = <PingTaskSummary>[];
    if (raw['tasks'] is List) {
      for (final item in raw['tasks'] as List) {
        if (item is Map) {
          tasks.add(PingTaskSummary.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    return PingRecordsResponse(
      records: recs,
      tasks: tasks,
      from: KomariFormatters.parseDate(raw['from']),
      to: KomariFormatters.parseDate(raw['to']),
    );
  }

  // -------------------------------------------------------------------------
  // Phase 2: Admin APIs (RPC2 with exact Go schemas + REST fallback)
  // -------------------------------------------------------------------------

  Future<List<NodeInfo>> adminListClients() async {
    try {
      final res = await rpcCall('admin:listClients');
      return _parseNodeCollection(res);
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet('/api/admin/client/list', unwrapStandard: false);
    if (res is Map && res['data'] != null) {
      return _parseNodeCollection(res['data']);
    }
    return _parseNodeCollection(res);
  }

  Future<({String uuid, String token})> adminAddClient({String name = ''}) async {
    final res = await _callAdminWithRestFallback(
      rpcMethod: 'admin:addClient',
      params: {if (name.trim().isNotEmpty) 'name': name.trim()},
      restPath: '/api/admin/client/add',
      restUnwrap: false,
    );
    if (res is Map) {
      final data = res['data'] is Map ? res['data'] as Map : res;
      return (
        uuid: (data['uuid'] ?? '').toString(),
        token: (data['token'] ?? '').toString(),
      );
    }
    throw const KomariException(
      kind: KomariErrorKind.invalidResponse,
      message: '创建节点响应异常',
    );
  }

  Future<String> adminGetClientToken(String uuid) async {
    try {
      final res = await rpcCall('admin:getClientToken', params: {'uuid': uuid});
      if (res is Map && res['token'] != null) return res['token'].toString();
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet(
      '/api/admin/client/$uuid/token',
      unwrapStandard: false,
    );
    if (res is Map) {
      if (res['token'] != null) return res['token'].toString();
      if (res['data'] is Map && (res['data'] as Map)['token'] != null) {
        return (res['data'] as Map)['token'].toString();
      }
    }
    return '';
  }

  Future<void> adminEditClient(String uuid, Map<String, dynamic> fields) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:editClient',
      params: {'uuid': uuid, ...fields},
      restPath: '/api/admin/client/$uuid/edit',
    );
  }

  Future<void> adminRemoveClient(String uuid) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:removeClient',
      params: {'uuid': uuid},
      restPath: '/api/admin/client/$uuid/remove',
    );
  }

  Future<void> adminOrderClients(Map<String, int> weights) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:orderClients',
      params: weights,
      restPath: '/api/admin/client/order',
    );
  }

  // --- Traffic management ---

  Future<AdminClientTraffic> adminGetClientTraffic(String uuid) async {
    try {
      final res = await rpcCall('admin:getClientTraffic', params: {'uuid': uuid});
      if (res is Map) {
        return AdminClientTraffic.fromJson(Map<String, dynamic>.from(res));
      }
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
    }
    final res = await restGet('/api/admin/client/$uuid/traffic');
    if (res is Map) {
      return AdminClientTraffic.fromJson(Map<String, dynamic>.from(res));
    }
    throw const KomariException(
      kind: KomariErrorKind.invalidResponse,
      message: '当前服务端版本不支持流量账期接口（需 Komari v1.6+）',
    );
  }

  Future<void> adminUpdateTrafficConfig({
    required String uuid,
    required String mode,
    int resetDay = 1,
    int intervalDays = 30,
    String? anchorDate,
    String timezone = 'Asia/Shanghai',
    int? trafficLimit,
    String? trafficLimitType,
    bool preserveCurrentUsage = true,
  }) async {
    final payload = <String, dynamic>{
      'uuid': uuid,
      'mode': mode,
      'reset_day': resetDay,
      'interval_days': intervalDays,
      if (anchorDate != null && anchorDate.trim().isNotEmpty)
        'anchor_date': anchorDate.trim(),
      'timezone': timezone,
      'traffic_limit': ?trafficLimit,
      'traffic_limit_type': ?trafficLimitType,
      'preserve_current_usage': preserveCurrentUsage,
    };
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:updateClientTrafficConfig',
      params: payload,
      restPath: '/api/admin/client/$uuid/traffic/config',
    );
  }

  Future<void> adminCalibrateTraffic({
    required String uuid,
    int? targetUp,
    int? targetDown,
    int? targetTotal,
    bool suppressAlert = true,
    String note = '',
  }) async {
    final payload = <String, dynamic>{
      'uuid': uuid,
      'target_up': ?targetUp,
      'target_down': ?targetDown,
      'target_total': ?targetTotal,
      'suppress_alert': suppressAlert,
      if (note.trim().isNotEmpty) 'note': note.trim(),
    };
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:calibrateClientTraffic',
      params: payload,
      restPath: '/api/admin/client/$uuid/traffic/calibrate',
    );
  }

  Future<void> adminResetTrafficCycle(String uuid, {String note = ''}) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:resetClientTrafficCycle',
      params: {'uuid': uuid, if (note.trim().isNotEmpty) 'note': note.trim()},
      restPath: '/api/admin/client/$uuid/traffic/reset',
    );
  }

  // --- Ping tasks ---

  Future<List<AdminPingTask>> adminGetAllPingTasks() async {
    dynamic res;
    try {
      res = await rpcCall('admin:getAllPingTasks');
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
      res = await restGet('/api/admin/ping/');
    }
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => AdminPingTask.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return const [];
  }

  Future<void> adminAddPingTask({
    required String name,
    required String target,
    required String type,
    required int interval,
    required List<String> clients,
    bool defaultOn = false,
  }) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:addPingTask',
      params: {
        'name': name.trim(),
        'target': target.trim(),
        'type': type,
        'interval': interval,
        'clients': clients,
        'default_on': defaultOn,
      },
      restPath: '/api/admin/ping/add',
    );
  }

  Future<void> adminEditPingTask(AdminPingTask task) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:editPingTask',
      params: {
        'tasks': [task.toJson()],
      },
      restPath: '/api/admin/ping/edit',
    );
  }

  Future<void> adminDeletePingTasks(List<int> ids) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:deletePingTask',
      params: {'id': ids},
      restPath: '/api/admin/ping/delete',
    );
  }

  // --- Batch remote exec (sensitive 2FA aware) ---

  Future<List<ExecTask>> adminGetTasks() async {
    dynamic res;
    try {
      res = await rpcCall('admin:getTasks');
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
      res = await restGet('/api/admin/task/all');
    }
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => ExecTask.fromJson(Map<String, dynamic>.from(e)))
          .toList()
          .reversed
          .toList();
    }
    return const [];
  }

  Future<String> adminExec({
    required String command,
    required List<String> clients,
    String? twoFactorCode,
  }) async {
    final res = await _callAdminWithRestFallback(
      rpcMethod: 'admin:exec',
      params: {'command': command, 'clients': clients},
      restPath: '/api/admin/task/exec',
      twoFactorCode: twoFactorCode,
    );
    if (res is Map && res['task_id'] != null) {
      return res['task_id'].toString();
    }
    return '';
  }

  Future<ExecTask?> adminGetTaskById(String taskId) async {
    try {
      final res = await rpcCall('admin:getTaskById', params: {'task_id': taskId});
      if (res is Map) return ExecTask.fromJson(Map<String, dynamic>.from(res));
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
      final res = await restGet('/api/admin/task/$taskId');
      if (res is Map) return ExecTask.fromJson(Map<String, dynamic>.from(res));
    }
    return null;
  }

  // --- Offline notifications ---

  Future<List<OfflineNotificationRule>> adminListOfflineNotifications() async {
    dynamic res;
    try {
      res = await rpcCall('admin:listOfflineNotifications');
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
      res = await restGet('/api/admin/notification/offline');
    }
    if (res is List) {
      return res
          .whereType<Map>()
          .map(
            (e) =>
                OfflineNotificationRule.fromJson(Map<String, dynamic>.from(e)),
          )
          .toList();
    }
    return const [];
  }

  Future<void> adminSaveOfflineNotification(OfflineNotificationRule rule) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:editOfflineNotification',
      params: [rule.toJson()],
      restPath: '/api/admin/notification/offline/edit',
    );
  }

  Future<void> adminToggleOfflineNotifications(
    List<String> uuids, {
    required bool enable,
  }) async {
    await _callAdminWithRestFallback(
      rpcMethod: enable
          ? 'admin:enableOfflineNotification'
          : 'admin:disableOfflineNotification',
      params: uuids,
      restPath: enable
          ? '/api/admin/notification/offline/enable'
          : '/api/admin/notification/offline/disable',
    );
  }

  Future<void> adminTestSendMessage() async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:testSendMessage',
      params: const <String, dynamic>{},
      restPath: '/api/admin/test/sendMessage',
    );
  }

  // --- Audit logs & sessions ---

  Future<({List<AuditLogEntry> logs, int total})> adminGetLogs({
    int page = 1,
    int limit = 50,
    String msgType = '',
    String query = '',
  }) async {
    dynamic res;
    final params = <String, dynamic>{
      'limit': limit.toString(), // Komari Go handler expects string limit/page
      'page': page.toString(),
      if (msgType.isNotEmpty) 'msg_type': msgType,
      if (query.trim().isNotEmpty) 'q': query.trim(),
    };
    try {
      res = await rpcCall('admin:getLogs', params: params);
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
      res = await restGet('/api/admin/logs', query: params);
    }
    if (res is Map) {
      final list = res['logs'] is List
          ? (res['logs'] as List)
              .whereType<Map>()
              .map((e) => AuditLogEntry.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <AuditLogEntry>[];
      return (logs: list, total: KomariFormatters.toInt(res['total'], list.length));
    }
    return (logs: const <AuditLogEntry>[], total: 0);
  }

  Future<({String current, List<AdminSession> sessions})> adminGetSessions() async {
    dynamic res;
    try {
      res = await rpcCall('admin:getSessions');
    } on KomariException catch (e) {
      if (e.isAuthFailure || e.kind == KomariErrorKind.network) rethrow;
      res = await restGet('/api/admin/session/get', unwrapStandard: false);
    }
    if (res is Map) {
      final list = res['data'] is List
          ? (res['data'] as List)
              .whereType<Map>()
              .map((e) => AdminSession.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <AdminSession>[];
      return (current: (res['current'] ?? '').toString(), sessions: list);
    }
    return (current: '', sessions: const <AdminSession>[]);
  }

  Future<void> adminDeleteSession(String session) async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:deleteSession',
      params: {'session': session},
      restPath: '/api/admin/session/remove',
    );
  }

  Future<void> adminDeleteAllSessions() async {
    await _callAdminWithRestFallback(
      rpcMethod: 'admin:deleteAllSessions',
      params: const <String, dynamic>{},
      restPath: '/api/admin/session/remove/all',
    );
  }

  Future<dynamic> _callAdminWithRestFallback({
    required String rpcMethod,
    required dynamic params,
    required String restPath,
    String? twoFactorCode,
    bool restUnwrap = true,
  }) async {
    try {
      return await rpcCall(
        rpcMethod,
        params: params,
        twoFactorCode: twoFactorCode,
      );
    } on KomariException catch (e) {
      if (e.needs2FA || e.isAuthFailure || e.kind == KomariErrorKind.network) {
        rethrow;
      }
      if (e.kind != KomariErrorKind.methodNotFound) {
        rethrow;
      }
    }
    return restPost(
      restPath,
      data: params,
      twoFactorCode: twoFactorCode,
      unwrapStandard: restUnwrap,
    );
  }

  /// Generates a ready-to-paste official Komari agent Linux install command.
  String buildAgentInstallCommand(String token) {
    return 'curl -fsSL https://raw.githubusercontent.com/komari-monitor/komari-agent/refs/heads/main/install.sh -o install.sh && chmod +x install.sh && sudo ./install.sh -e $baseUrl -t $token';
  }
}
