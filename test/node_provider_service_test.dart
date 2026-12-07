import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:komari_app/core/storage/snapshot_cache.dart';
import 'package:komari_app/core/utils/node_provider_service.dart';
import 'package:komari_app/data/models/app_settings.dart';
import 'package:komari_app/data/models/komari_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef _MockResponder = ({int status, Object body}) Function(Uri uri);

class _FakeHttpAdapter implements HttpClientAdapter {
  _FakeHttpAdapter(this.responder);

  final _MockResponder responder;
  final List<String> requestedUrls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requestedUrls.add(options.uri.toString());
    final res = responder(options.uri);
    final bytes = utf8.encode(
      res.body is String ? res.body as String : jsonEncode(res.body),
    );
    return ResponseBody.fromBytes(
      bytes,
      res.status,
      headers: {
        Headers.contentTypeHeader: ['application/json; charset=utf-8'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('isPublicIp', () {
    test('accepts globally routable IPv4 and IPv6 addresses', () {
      expect(isPublicIp('1.1.1.1'), isTrue);
      expect(isPublicIp('103.175.16.42'), isTrue);
      expect(isPublicIp('2606:4700:4700::1111'), isTrue);
      expect(isPublicIp('[2400:cb00::1]'), isTrue);
      expect(isPublicIp('::ffff:8.8.8.8'), isTrue);
    });

    test('rejects private, CGNAT, loopback, docs, and masked guest IPs', () {
      for (final ip in [
        '',
        '1.*.*.*',
        '2001:*:*:*:*:*:*:*',
        '10.0.0.1',
        '127.0.0.1',
        '100.64.0.1',
        '169.254.1.1',
        '172.16.5.1',
        '192.168.1.1',
        '198.51.100.1',
        '203.0.113.5',
        '224.0.0.1',
        '0.0.0.0',
        '256.1.1.1',
        '01.2.3.4',
        '::1',
        'fe80::1',
        'fc00::1',
        '2001:db8::1',
        '2002:c000:0201::1',
        '3fff::1',
        '::ffff:10.0.0.5',
      ]) {
        expect(isPublicIp(ip), isFalse, reason: 'Expected $ip to be rejected');
      }
    });
  });

  group('resolveProviderInfo', () {
    test('falls back to cleaned org name like Evoxt Sdn. Bhd.', () {
      final res = resolveProviderInfo(
        metadata: 'MY-01',
        org: 'AS149440 Evoxt Sdn. Bhd.',
        asn: 'AS149440',
      );
      expect(res, isNotNull);
      expect(res!.displayName, 'Evoxt Sdn. Bhd.');
      expect(res.network?.source, ProviderMatchSource.fallbackOrg);
    });

    test('combines distinct seller and network names, deduplicates identical ones', () {
      final split = resolveProviderInfo(
        metadata: 'HK DMIT Pro',
        org: 'Cloudflare, Inc.',
        asn: 'AS13335',
      );
      expect(split?.displayName, 'DMIT / Cloudflare');
      expect(split?.seller?.name, 'DMIT');
      expect(split?.network?.name, 'Cloudflare');

      final same = resolveProviderInfo(
        metadata: 'JP Vultr HighFreq',
        org: 'The Constant Company, LLC',
        asn: 'AS20473',
      );
      expect(same?.seller?.name, 'Vultr');
      expect(same?.displayName, 'Vultr / Vultr (Choopa)');

      final exactSame = resolveProviderInfo(
        metadata: 'DE Hetzner AX41',
        org: 'Hetzner Online GmbH',
        asn: 'AS24940',
      );
      expect(exactSame?.displayName, 'Hetzner');
    });

    test('avoids false positives on generic VPS text and short words', () {
      expect(
        resolveProviderInfo(metadata: 'HK VPS Node 01'),
        isNull,
      );
      expect(
        resolveProviderInfo(metadata: 'HK v.ps Tokyo')?.displayName,
        'V.PS (xTom)',
      );
      expect(
        resolveProviderInfo(metadata: 'flaws-test-server'),
        isNull,
      );
      expect(
        resolveProviderInfo(metadata: 'AWS Tokyo EC2')?.displayName,
        'Amazon AWS',
      );
      expect(
        resolveProviderInfo(metadata: '广州腾讯云轻量')?.displayName,
        '腾讯云',
      );
    });
  });

  group('NodeProviderService', () {
    late SnapshotCache cache;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      cache = SnapshotCache(prefs);
    });

    test('uses ip.sb first, formats display line, and caches result', () async {
      final adapter = _FakeHttpAdapter((uri) {
        expect(uri.host, 'api.ip.sb');
        return (
          status: 200,
          body: {
            'city': 'Kuala Lumpur',
            'country_code': 'MY',
            'organization': 'Evoxt Sdn. Bhd.',
            'asn': 149440,
            'latitude': 3.139,
            'longitude': 101.6869,
          },
        );
      });
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NodeProviderService(cache, dio);

      const node = NodeInfo(
        uuid: 'n1',
        name: 'MY-01',
        region: '🇲🇾',
        ipv4: '103.175.16.42',
      );

      final first = await service.resolveNode(node, allowGeoLookup: true);
      expect(first.displayLine, 'Kuala Lumpur · Evoxt Sdn. Bhd. · AS149440');
      expect(first.geo?.source, 'ip.sb');
      expect(first.geo?.fromCache, isFalse);
      expect(adapter.requestedUrls.length, 1);

      // Second call uses cache (no extra HTTP request).
      final second = await service.resolveNode(node, allowGeoLookup: true);
      expect(second.displayLine, 'Kuala Lumpur · Evoxt Sdn. Bhd. · AS149440');
      expect(second.geo?.fromCache, isTrue);
      expect(adapter.requestedUrls.length, 1);

      // Fresh service instance hits SharedPreferences cache.
      final service2 = NodeProviderService(cache, dio);
      final instant = service2.buildInstantMetadata(node, allowGeoLookup: true);
      expect(instant.loading, isFalse);
      expect(instant.displayLine, 'Kuala Lumpur · Evoxt Sdn. Bhd. · AS149440');

      final removed = await service2.clearCache();
      expect(removed, 1);
    });

    test('falls back across ip.sb -> ipinfo.io -> ipwho.is -> ipapi.co', () async {
      final adapter = _FakeHttpAdapter((uri) {
        if (uri.host == 'api.ip.sb') return (status: 429, body: {'error': 1});
        if (uri.host == 'ipinfo.io') return (status: 500, body: 'fail');
        if (uri.host == 'ipwho.is') {
          return (status: 200, body: {'success': false, 'message': 'rate limit'});
        }
        return (
          status: 200,
          body: {
            'city': 'Tokyo',
            'country_code': 'JP',
            'org': 'Vultr Holdings, LLC',
            'asn': 'AS20473',
          },
        );
      });
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NodeProviderService(cache, dio);

      const node = NodeInfo(
        uuid: 'n2',
        name: 'JP-Edge',
        region: '🇯🇵',
        ipv4: '192.168.1.10', // skipped (private)
        ipv6: '2001:19f0:7001::1', // queried
      );

      final meta = await service.resolveNode(node, allowGeoLookup: true);
      expect(adapter.requestedUrls.length, 4);
      expect(meta.geo?.source, 'ipapi.co');
      expect(meta.geo?.queriedIp, '2001:19f0:7001::1');
      expect(meta.displayLine, 'Tokyo · Vultr (Choopa) · AS20473');
    });

    test('guest masked IPs fall back to offline region + keyword without network calls', () async {
      final adapter = _FakeHttpAdapter((uri) {
        fail('Should not hit network for masked guest IP: $uri');
      });
      final dio = Dio()..httpClientAdapter = adapter;
      final service = NodeProviderService(cache, dio);

      const guestNode = NodeInfo(
        uuid: 'n3',
        name: 'SG RackNerd KVM',
        region: '🇸🇬',
        ipv4: '103.*.*.*',
      );

      final meta = await service.resolveNode(guestNode, allowGeoLookup: true);
      expect(meta.hasPublicIp, isFalse);
      expect(meta.displayLine, 'Singapore · RackNerd');
      expect(adapter.requestedUrls, isEmpty);
    });

    test('AppSettings.enableIpGeoLookup defaults to true and round-trips false', () {
      final fromLegacy = AppSettings.fromJson(const {'compactCards': true});
      expect(fromLegacy.enableIpGeoLookup, isTrue);

      final disabled = fromLegacy.copyWith(enableIpGeoLookup: false);
      final roundTripped = AppSettings.fromJson(disabled.toJson());
      expect(roundTripped.enableIpGeoLookup, isFalse);
    });
  });
}
