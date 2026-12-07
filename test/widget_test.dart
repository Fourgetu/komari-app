import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/app/theme/sao_theme.dart';
import 'package:komari_app/background/widget_sync.dart';
import 'package:komari_app/core/network/komari_client.dart';
import 'package:komari_app/core/network/rpc_models.dart';
import 'package:komari_app/core/storage/secure_vault.dart';
import 'package:komari_app/core/utils/currency_service.dart';
import 'package:komari_app/core/utils/formatters.dart';
import 'package:komari_app/core/utils/ping_processor.dart';
import 'package:komari_app/data/models/app_settings.dart';
import 'package:komari_app/data/models/komari_models.dart';
import 'package:komari_app/data/models/server_profile.dart';
import 'package:komari_app/shared/widgets/sao_hud_graphics.dart';
import 'package:komari_app/shared/widgets/sao_widgets.dart';
import 'package:material_ui/material_ui.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  dynamic body, {
  int status = 200,
  Map<String, List<String>>? headers,
}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: ['application/json'],
      ...?headers,
    },
  );
}

void main() {
  group('KomariWidgetSync', () {
    test('builds a typed snapshot for cluster and target node', () {
      final node = NodeInfo(
        uuid: 'node-1',
        name: 'Tokyo-01',
        region: 'JP',
        cpuCores: 8,
        memTotal: 1024,
        diskTotal: 4096,
      );
      final secondNode = NodeInfo(
        uuid: 'node-2',
        name: 'Los-Angeles',
        region: 'US',
        cpuCores: 4,
        memTotal: 2048,
        diskTotal: 8192,
      );
      final server = ServerProfile(
        id: 'site-1',
        name: 'Test site',
        baseUrl: 'https://example.test',
        createdAt: DateTime.utc(2026),
      );
      final payload = KomariWidgetSync.buildPayload(
        server: server,
        siteTitle: 'Komari test',
        nodes: [node, secondNode],
        statuses: {
          node.uuid: NodeStatus(
            uuid: node.uuid,
            online: true,
            cpu: 12,
            ram: 512,
            ramTotal: 1024,
            swap: 128,
            swapTotal: 0,
            load1: 2.5,
            load5: 1.5,
            load15: 0.5,
            disk: 2048,
            diskTotal: 4096,
            netIn: 100,
            netOut: 200,
            netTotalUp: 1000,
            netTotalDown: 2000,
            uptime: 172800,
            ping: {
              '1': PingStat(
                taskId: '1',
                name: 'Tokyo',
                latest: 41,
                avg: 44,
                tail: 0,
                loss: 0.04,
                min: 40,
                max: 45,
              ),
              '2': PingStat(
                taskId: '2',
                name: 'Los Angeles',
                latest: -1,
                avg: 123,
                tail: 0,
                loss: 5.26,
                min: 120,
                max: 125,
              ),
              '3': PingStat(
                taskId: '3',
                name: 'Singapore',
                latest: 0,
                avg: 97,
                tail: 0,
                loss: 0.55,
                min: 95,
                max: 100,
              ),
              '4': PingStat(
                taskId: '4',
                name: 'Sydney',
                latest: 200,
                avg: 180,
                tail: 0,
                loss: 2.14,
                min: 180,
                max: 210,
              ),
            },
          ),
          secondNode.uuid: NodeStatus(
            uuid: secondNode.uuid,
            online: false,
            cpu: 0,
            ram: 0,
            ramTotal: 2048,
            disk: 0,
            diskTotal: 8192,
            netIn: 0,
            netOut: 0,
            netTotalUp: 1000,
            netTotalDown: 2000,
          ),
        },
        settings: const AppSettings(),
      );

      expect(
        payload.keys,
        containsAll([
          'cluster_title',
          'cluster_online',
          'cluster_offline_count',
          'cluster_cpu',
          'cluster_cpu_int',
          'cluster_online_int',
          'cluster_ram_int',
          'cluster_swap_int',
          'cluster_disk_int',
          'cluster_speed',
          'cluster_up_speed',
          'cluster_down_speed',
          'cluster_up_total',
          'cluster_down_total',
          'cluster_count_text',
          'cluster_total_count',
          'cluster_time',
          'cluster_ping_json',
          'cluster_expiry',
          'cluster_updated',
          'node_uuid',
          'node_name',
          'node_status',
          'node_online',
          'node_cpu_text',
          'node_cpu_int',
          'node_ram_text',
          'node_ram_int',
          'node_swap_int',
          'node_disk_int',
          'node_load1',
          'node_load5',
          'node_load15',
          'node_cores',
          'node_up_speed',
          'node_down_speed',
          'node_up_total',
          'node_down_total',
          'node_uptime_days',
          'node_ping_json',
          'node_ping_avg_ms',
          'node_ping_avg_loss',
          'node_speed',
          'node_updated',
          'snapshot_written_at',
          'nodes_json',
        ]),
      );
      expect(payload['node_name'], '${node.flagEmoji} ${node.name}');
      expect(payload['node_swap_int'], 0);
      expect(payload['node_disk_int'], 50);
      expect(payload['node_load1'], 2.5);
      expect(payload['node_cores'], 8);
      expect(payload['node_up_total'], '1000 B');
      expect(payload['node_uptime_days'], 2);
      expect(payload['cluster_online_int'], 50);
      expect(payload['cluster_ram_int'], 50);
      expect(payload['cluster_swap_int'], 0);
      expect(payload['cluster_disk_int'], 50);
      expect(payload['cluster_up_total'], '1.95 KB');
      expect(payload['cluster_down_total'], '3.91 KB');
      expect(payload['cluster_count_text'], '1 / 2');
      expect(payload['cluster_total_count'], 2);
      expect(payload['node_ping_avg_ms'], 121);
      expect(payload['node_ping_avg_loss'], 2.0);
      final expectedPingSamples = [
        {'name': 'Tokyo', 'ms': 41, 'loss': 0.0},
        {'name': 'Los Angeles', 'ms': 123, 'loss': 5.3},
        {'name': 'Singapore', 'ms': -1, 'loss': 0.6},
      ];
      expect(
        jsonDecode(payload['node_ping_json']! as String),
        expectedPingSamples,
      );
      final serializedNodes = (jsonDecode(
        payload['nodes_json']! as String,
      ) as List<dynamic>).cast<Map<String, dynamic>>();
      expect(
        serializedNodes.map((fields) => [fields['uuid'], fields['name']]),
        [
          [node.uuid, '${node.flagEmoji} ${node.name}'],
          [secondNode.uuid, '${secondNode.flagEmoji} ${secondNode.name}'],
        ],
      );
      expect(serializedNodes[0]['swap_int'], 0);
      expect(serializedNodes[0]['load1'], 2.5);
      expect(serializedNodes[1]['up_speed'], '--');
      expect(serializedNodes[0]['ping'], expectedPingSamples);
      expect(serializedNodes[1]['ping_avg_ms'], -1);
      expect(
        DateTime.tryParse(payload['snapshot_written_at']! as String),
        isNotNull,
      );
    });

    test('floors cluster online percentage', () {
      final nodes = List.generate(
        200,
        (index) => NodeInfo(
          uuid: 'node-$index',
          name: 'Node $index',
          region: 'US',
          cpuCores: 1,
          memTotal: 1024,
          diskTotal: 1024,
        ),
      );
      final statuses = {
        for (final node in nodes.take(199))
          node.uuid: NodeStatus(uuid: node.uuid, online: true),
      };
      final payload = KomariWidgetSync.buildPayload(
        server: ServerProfile(
          id: 'site-1',
          name: 'Test site',
          baseUrl: 'https://example.test',
          createdAt: DateTime.utc(2026),
        ),
        siteTitle: 'Komari test',
        nodes: nodes,
        statuses: statuses,
        settings: const AppSettings(),
      );

      expect(payload['cluster_online_int'], 99);
    });

    test('aggregates cluster ping tasks by online node count', () {
      NodeInfo node(String uuid) => NodeInfo(
        uuid: uuid,
        name: uuid,
        region: 'US',
        cpuCores: 1,
        memTotal: 1024,
        diskTotal: 1024,
      );

      PingStat ping(String id, String name, int latest, int avg, double loss) =>
          PingStat(
            taskId: id,
            name: name,
            latest: latest,
            avg: avg,
            tail: 0,
            loss: loss,
            min: 0,
            max: 0,
          );

      NodeStatus status(String uuid, bool online, Map<String, PingStat> ping) =>
          NodeStatus(uuid: uuid, online: online, ping: ping);

      final nodes = [node('node-a'), node('node-b'), node('node-offline')];
      final payload = KomariWidgetSync.buildPayload(
        server: ServerProfile(
          id: 'site-1',
          name: 'Test site',
          baseUrl: 'https://example.test',
          createdAt: DateTime.utc(2026),
        ),
        siteTitle: 'Komari test',
        nodes: nodes,
        statuses: {
          'node-a': status('node-a', true, {
            '1': ping('1', 'Task A', 100, 100, 1.1),
            '2': ping('2', 'Task B', 200, 200, 3.1),
            '3': ping('3', 'Task C', -1, 300, 5.4),
            '4': ping('4', 'Task D', 50, 50, 9),
          }),
          'node-b': status('node-b', true, {
            '1': ping('1', 'Task A', 150, 150, 2.9),
            '2': ping('2', 'Task B', 250, 250, 4.9),
            '3': ping('3', 'Task C', 0, 170, 6.6),
          }),
          'node-offline': status('node-offline', false, {
            '4': ping('4', 'Task D', 80, 80, 1),
          }),
        },
        settings: const AppSettings(),
      );

      final clusterPings = (jsonDecode(
        payload['cluster_ping_json']! as String,
      ) as List<dynamic>).cast<Map<String, dynamic>>();
      expect(
        clusterPings
            .map((ping) => [ping['name'], ping['ms'], ping['loss']])
            .toList(),
        [
          ['Task A', 125, 2.0],
          ['Task B', 225, 4.0],
          ['Task C', 300, 6.0],
        ],
      );
      final nodesJson = (jsonDecode(
        payload['nodes_json']! as String,
      ) as List<dynamic>).cast<Map<String, dynamic>>();
      final offlineNode = nodesJson.singleWhere(
        (node) => node['uuid'] == 'node-offline',
      );
      final offlinePing =
          (offlineNode['ping'] as List<dynamic>).single as Map<String, dynamic>;
      expect(offlinePing['ms'], -1);
    });

    test('clears the selected node when the site has no nodes', () {
      final payload = KomariWidgetSync.buildPayload(
        server: ServerProfile(
          id: 'site-1',
          name: 'Test site',
          baseUrl: 'https://example.test',
          createdAt: DateTime.utc(2026),
        ),
        siteTitle: 'Komari test',
        nodes: const [],
        statuses: const {},
        settings: const AppSettings(),
      );

      expect(payload['nodes_json'], '[]');
      expect(payload['cluster_ping_json'], '[]');
      expect(payload['node_uuid'], '');
      expect(payload['node_ping_json'], '[]');
      expect(payload['node_ping_avg_ms'], -1);
      expect(payload['node_ping_avg_loss'], 0.0);
      expect(payload['cluster_online'], '暂无节点数据');
      expect(payload['cluster_expiry'], '暂无数据');
      expect(payload['cluster_total_count'], 0);
      expect(payload['node_swap_int'], 0);
      expect(payload['node_disk_int'], 0);
      expect(payload['node_load1'], 0.0);
      expect(payload['node_cores'], 0);
      expect(payload['node_up_speed'], '--');
      expect(payload['cluster_online_int'], 0);
      expect(payload['cluster_ram_int'], 0);
      expect(payload['cluster_up_total'], '--');
      expect(payload['cluster_down_speed'], '--');
    });
  });

  group('KomariFormatters', () {
    test('formats bytes and speeds cleanly', () {
      expect(KomariFormatters.formatBytes(653), '653 B');
      expect(KomariFormatters.formatBytes(1024), '1.00 KB');
      expect(KomariFormatters.formatBytes(40 * 1024 * 1024 * 1024 * 1024), '40.00 TB');
      expect(KomariFormatters.formatSpeed(0), '0 B/s');
      expect(KomariFormatters.formatSpeed(1536), '1.50 KB/s');
    });

    test('formats compact chart-axis bytes', () {
      expect(KomariFormatters.formatAxisBytes(0), '0');
      expect(KomariFormatters.formatAxisBytes(900), '900B');
      expect(KomariFormatters.formatAxisBytes(655.9 * 1024 * 1024), '656M');
      expect(KomariFormatters.formatAxisBytes(1.9 * 1024 * 1024 * 1024), '1.9G');
      expect(KomariFormatters.formatAxisBytes(24.1 * 1024 * 1024 * 1024), '24G');
      expect(KomariFormatters.formatAxisBytes(8.0 * 1024 * 1024 * 1024), '8G');
    });

    test('maps bandwidth intensity to Chinese labels', () {
      expect(KomariFormatters.bandwidthRatingLabel(0), '空闲');
      expect(KomariFormatters.bandwidthRatingLabel(125000), '轻载');
      expect(KomariFormatters.bandwidthRatingLabel(12500000), '中载');
      expect(KomariFormatters.bandwidthRatingLabel(62500000), '高载');
      expect(KomariFormatters.bandwidthRatingLabel(125000000), '峰值');
    });

    test('computes used traffic across all 5 Komari limit types', () {
      expect(KomariFormatters.computeUsedTraffic(100, 300, 'max'), 300);
      expect(KomariFormatters.computeUsedTraffic(100, 300, 'min'), 100);
      expect(KomariFormatters.computeUsedTraffic(100, 300, 'sum'), 400);
      expect(KomariFormatters.computeUsedTraffic(100, 300, 'up'), 100);
      expect(KomariFormatters.computeUsedTraffic(100, 300, 'down'), 300);
    });

    test('normalizes both flag emojis and ISO region codes', () {
      expect(KomariFormatters.normalizeRegionCode('🇺🇸'), 'US');
      expect(KomariFormatters.normalizeRegionCode('🇭🇰'), 'HK');
      expect(KomariFormatters.normalizeRegionCode('jp'), 'JP');
      expect(KomariFormatters.regionFlagEmoji('US'), '🇺🇸');
      expect(KomariFormatters.regionFlagEmoji('🇭🇰'), '🇭🇰');
    });

    test('calculates expiry days and ignores Go zero timestamp', () {
      expect(KomariFormatters.parseDate('0001-01-01T00:00:00Z'), isNull);
      final now = DateTime.utc(2026, 12, 7, 12, 0, 0);
      expect(
        KomariFormatters.daysUntilExpiry(DateTime.utc(2026, 12, 12, 12), now: now),
        5,
      );
      expect(
        KomariFormatters.daysUntilExpiry(DateTime.utc(2026, 12, 5, 12), now: now),
        -2,
      );
    });

    test('converts currencies with fallback rates', () {
      final rates = {'USD': 1.0, 'CNY': 7.2, 'EUR': 0.9};
      final cny = CurrencyService.convert(
        10,
        fromRaw: r'$',
        toCode: 'CNY',
        usdRates: rates,
      );
      expect(cny, closeTo(72.0, 0.001));
    });
  });

  group('PingSeriesProcessor', () {
    final base = DateTime.utc(2026, 12, 7, 10, 0);

    test('breaks gaps when connectGaps is false and bridges when true', () {
      final raw = [
        PingRecord(taskId: 1, time: base, value: 120),
        PingRecord(taskId: 1, time: base.add(const Duration(minutes: 1)), value: -1),
        PingRecord(taskId: 1, time: base.add(const Duration(minutes: 2)), value: 130),
      ];

      final broken = PingSeriesProcessor.process(
        raw,
        smoothSpikes: false,
        connectGaps: false,
      );
      expect(broken.length, 3);
      expect(broken[1].isLoss, isTrue);
      expect(broken[1].displayMs, isNull);

      final bridged = PingSeriesProcessor.process(
        raw,
        smoothSpikes: false,
        connectGaps: true,
      );
      expect(bridged.length, 2);
      expect(bridged.every((p) => p.displayMs != null), isTrue);
    });

    test('clamps extreme spike while preserving rawMs when smoothSpikes is true', () {
      final values = [100, 102, 99, 101, 2500, 100, 98, 103, 101];
      final raw = [
        for (var i = 0; i < values.length; i++)
          PingRecord(
            taskId: 1,
            time: base.add(Duration(minutes: i)),
            value: values[i],
          ),
      ];

      final processed = PingSeriesProcessor.process(
        raw,
        smoothSpikes: true,
        connectGaps: false,
      );
      final spike = processed[4];
      expect(spike.rawMs, 2500);
      expect(spike.isClamped, isTrue);
      expect(spike.displayMs!, lessThan(300));
    });
  });

  group('KomariClient protocol, fallback & auth', () {
    test('parses RPC2 getNodes map and getNodesLatestStatus with ping stats', () async {
      final vault = MemorySecureVault();
      await vault.writeApiKey('s1', 'super-secret-api-key-1234');
      final dio = Dio(BaseOptions(baseUrl: 'https://example.test'));
      final adapter = _MockAdapter((req) {
        final body = req.data as Map<String, dynamic>;
        expect(req.headers['Authorization'], 'Bearer super-secret-api-key-1234');
        if (body['method'] == 'common:getNodes') {
          return _jsonResponse({
            'jsonrpc': '2.0',
            'id': body['id'],
            'result': {
              'n1': {
                'uuid': 'n1',
                'name': 'LAX-01',
                'region': '🇺🇸',
                'cpu_cores': 3,
                'mem_total': 4096,
              },
            },
          });
        }
        return _jsonResponse({
          'jsonrpc': '2.0',
          'id': body['id'],
          'result': {
            'n1': {
              'client': 'n1',
              'cpu': 22.5,
              'ram': 1024,
              'ram_total': 4096,
              'net_in': 7500,
              'net_out': 653,
              'online': true,
              'uptime': 8467200,
              'ping': {
                '1': {
                  'name': '福建移动',
                  'latest': 168,
                  'avg': 165,
                  'loss': 2.5,
                  'min': 150,
                  'max': 210,
                  'tail': 0.12,
                },
              },
            },
          },
        });
      });
      dio.httpClientAdapter = adapter;

      final client = KomariClient(
        profile: ServerProfile(
          id: 's1',
          name: 'Test',
          baseUrl: 'https://example.test',
          authMode: AuthMode.apiKey,
          createdAt: DateTime.utc(2026),
        ),
        vault: vault,
        dio: dio,
      );

      final nodes = await client.getNodes();
      expect(nodes.length, 1);
      expect(nodes.first.regionCode, 'US');

      final statuses = await client.getNodesLatestStatus();
      expect(statuses['n1']?.online, isTrue);
      expect(statuses['n1']?.ping['1']?.name, '福建移动');
      expect(statuses['n1']?.ping['1']?.latest, 168);
    });

    test('falls back to REST /api/nodes when RPC2 returns 404', () async {
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://legacy.test',
          validateStatus: (s) => s != null && s < 600,
        ),
      );
      dio.httpClientAdapter = _MockAdapter((req) {
        if (req.path == '/api/rpc2') {
          return _jsonResponse({'error': 'not found'}, status: 404);
        }
        if (req.path == '/api/nodes') {
          return _jsonResponse({
            'status': 'success',
            'data': [
              {'uuid': 'legacy-1', 'name': 'HK-Legacy', 'region': 'HK'},
            ],
          });
        }
        return _jsonResponse({}, status: 404);
      });

      final client = KomariClient(
        profile: ServerProfile(
          id: 's2',
          name: 'Legacy',
          baseUrl: 'https://legacy.test',
          createdAt: DateTime.utc(2026),
        ),
        vault: MemorySecureVault(),
        dio: dio,
      );

      final nodes = await client.getNodes();
      expect(nodes.single.name, 'HK-Legacy');
    });

    test('login extracts session_token and surfaces 2FA requirement', () async {
      final vault = MemorySecureVault();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://auth.test',
          validateStatus: (s) => s != null && s < 600,
        ),
      );
      dio.httpClientAdapter = _MockAdapter((req) {
        final data = req.data as Map<String, dynamic>;
        if (data['2fa_code'] == null) {
          return _jsonResponse(
            {'status': 'error', 'message': '2FA code is required'},
            status: 401,
          );
        }
        return _jsonResponse({
          'status': 'success',
          'data': {
            'set-cookie': {'session_token': 'tok_abc_999'},
          },
        });
      });

      final client = KomariClient(
        profile: ServerProfile(
          id: 's3',
          name: 'Auth',
          baseUrl: 'https://auth.test',
          authMode: AuthMode.password,
          createdAt: DateTime.utc(2026),
        ),
        vault: vault,
        dio: dio,
      );

      expect(
        () => client.loginWithPassword(username: 'admin', password: 'pw'),
        throwsA(
          isA<KomariException>().having(
            (e) => e.kind,
            'kind',
            KomariErrorKind.twoFactorRequired,
          ),
        ),
      );

      final tok = await client.loginWithPassword(
        username: 'admin',
        password: 'pw',
        twoFactorCode: '123456',
      );
      expect(tok, 'tok_abc_999');
      expect(await vault.readSessionToken('s3'), 'tok_abc_999');
    });

    test('admin:exec attaches X-2FA-Code header and params.2fa_code', () async {
      final vault = MemorySecureVault();
      await vault.writeSessionToken('s4', 'sess_xyz');
      final dio = Dio(BaseOptions(baseUrl: 'https://ops.test'));
      final adapter = _MockAdapter((req) {
        final body = req.data as Map<String, dynamic>;
        final params = body['params'] as Map<String, dynamic>;
        expect(req.headers['Cookie'], 'session_token=sess_xyz');
        expect(req.headers['X-2FA-Code'], '654321');
        expect(params['2fa_code'], '654321');
        return _jsonResponse({
          'jsonrpc': '2.0',
          'id': body['id'],
          'result': {'task_id': 'task_001'},
        });
      });
      dio.httpClientAdapter = adapter;

      final client = KomariClient(
        profile: ServerProfile(
          id: 's4',
          name: 'Ops',
          baseUrl: 'https://ops.test',
          authMode: AuthMode.password,
          createdAt: DateTime.utc(2026),
        ),
        vault: vault,
        dio: dio,
      );

      final tid = await client.adminExec(
        command: 'uptime',
        clients: ['u1'],
        twoFactorCode: '654321',
      );
      expect(tid, 'task_001');
    });
  });

  group('NodeDailyTraffic', () {
    test('calculates cumulative counter delta and peak speeds', () {
      final t0 = DateTime.utc(2026, 12, 7, 0, 0);
      final recs = [
        LoadRecord(
          client: 'n1',
          time: t0,
          netIn: 100,
          netOut: 50,
          netTotalDown: 1000,
          netTotalUp: 500,
        ),
        LoadRecord(
          client: 'n1',
          time: t0.add(const Duration(hours: 1)),
          netIn: 5000,
          netOut: 1200,
          netTotalDown: 9000,
          netTotalUp: 2500,
        ),
      ];
      final daily = NodeDailyTraffic.fromRecords(recs);
      expect(daily.downBytes, 8000);
      expect(daily.upBytes, 2000);
      expect(daily.peakDownSpeed, 5000);
      expect(daily.peakUpSpeed, 1200);
    });
  });

  group('AppSkin & AppSettings multi-skin preferences', () {
    test('matches Komari server theme strings to built-in skins with fallback', () {
      expect(AppSkin.matchServerTheme('SAO'), AppSkin.saoAurora);
      expect(AppSkin.matchServerTheme('Komari-Theme-SAO'), AppSkin.saoAurora);
      expect(AppSkin.matchServerTheme('PurCarte'), AppSkin.purCarte);
      expect(AppSkin.matchServerTheme('default'), AppSkin.official);
      expect(AppSkin.matchServerTheme('cyber-dark'), AppSkin.cyberNeon);
      expect(AppSkin.matchServerTheme('sakura-pink'), AppSkin.sakuraRose);
      expect(
        AppSkin.matchServerTheme('custom-unknown', fallback: AppSkin.saoEmerald),
        AppSkin.saoEmerald,
      );
    });

    test('round-trips skin and autoMatchServerTheme in AppSettings JSON', () {
      const defaults = AppSettings();
      expect(defaults.skin, AppSkin.saoAurora);
      expect(defaults.autoMatchServerTheme, isTrue);

      final updated = defaults.copyWith(
        skin: AppSkin.purCarte,
        autoMatchServerTheme: false,
      );
      final restored = AppSettings.fromJson(updated.toJson());
      expect(restored.skin, AppSkin.purCarte);
      expect(restored.autoMatchServerTheme, isFalse);
    });

    test('maps stability score to Chinese rank grades', () {
      expect(HudRankBadge.rankLabel(95), '极佳');
      expect(HudRankBadge.rankLabel(90), '优秀');
      expect(HudRankBadge.rankLabel(82), '良好');
      expect(HudRankBadge.rankLabel(70), '一般');
      expect(HudRankBadge.rankLabel(55), '较差');
      expect(HudRankBadge.rankLabel(54.9), '异常');
    });
  });

  testWidgets('SaoAnimatedNumber preserves text and decimal places', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Column(
          children: [
            SaoAnimatedNumber(
              text: 'offline',
              style: const TextStyle(fontSize: 16),
            ),
            SaoAnimatedNumber(
              text: '12.30',
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
      ),
    );

    expect(find.text('offline'), findsOneWidget);
    expect(find.text('12.30'), findsOneWidget);
  });
}
