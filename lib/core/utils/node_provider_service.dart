import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';

import '../../data/models/komari_models.dart';
import '../storage/snapshot_cache.dart';
import 'formatters.dart';

/// How a VPS / network provider label was matched.
enum ProviderMatchSource {
  metadata('节点名称 / 备注 / 标签'),
  asn('ASN 映射'),
  org('IP 组织名'),
  fallbackOrg('原始组织名');

  const ProviderMatchSource(this.label);
  final String label;
}

class ProviderMatch {
  const ProviderMatch({
    required this.name,
    required this.source,
    this.matched,
  });

  final String name;
  final ProviderMatchSource source;
  final String? matched;
}

class ProviderResolveResult {
  const ProviderResolveResult({
    required this.primaryName,
    required this.displayName,
    this.seller,
    this.network,
  });

  final String primaryName;

  /// Combines `seller / network` when a reseller/seller keyword and the
  /// underlying IP network differ; otherwise equals [primaryName].
  final String displayName;

  final ProviderMatch? seller;
  final ProviderMatch? network;
}

/// Cached result from an online IP geolocation / ASN lookup.
class IpGeoInfo {
  const IpGeoInfo({
    this.city,
    this.countryCode,
    this.org,
    this.asn,
    this.lat,
    this.lng,
    this.source,
    this.queriedIp,
    this.fromCache = false,
  });

  final String? city;
  final String? countryCode;
  final String? org;
  final String? asn;
  final double? lat;
  final double? lng;
  final String? source;
  final String? queriedIp;
  final bool fromCache;

  bool get hasUsefulInfo =>
      (city?.isNotEmpty ?? false) ||
      (org?.isNotEmpty ?? false) ||
      (asn?.isNotEmpty ?? false);

  IpGeoInfo copyWith({bool? fromCache, String? queriedIp}) => IpGeoInfo(
    city: city,
    countryCode: countryCode,
    org: org,
    asn: asn,
    lat: lat,
    lng: lng,
    source: source,
    queriedIp: queriedIp ?? this.queriedIp,
    fromCache: fromCache ?? this.fromCache,
  );

  Map<String, dynamic> toJson() => {
    'city': ?city,
    'countryCode': ?countryCode,
    'org': ?org,
    'asn': ?asn,
    'lat': ?lat,
    'lng': ?lng,
    'source': ?source,
    'queriedIp': ?queriedIp,
  };

  factory IpGeoInfo.fromJson(Map<String, dynamic> json) => IpGeoInfo(
    city: _pickString([json['city']]),
    countryCode: _pickString([json['countryCode']]),
    org: _pickString([json['org']]),
    asn: _pickString([json['asn']]),
    lat: _toFinite(json['lat']),
    lng: _toFinite(json['lng']),
    source: _pickString([json['source']]),
    queriedIp: _pickString([json['queriedIp']]),
    fromCache: true,
  );
}

/// Resolved provider + geo display state for a single [NodeInfo].
class NodeProviderMetadata {
  const NodeProviderMetadata({
    this.geo,
    this.provider,
    this.loading = false,
    this.geoEnabled = true,
    this.hasPublicIp = false,
    this.regionFallback = '',
  });

  final IpGeoInfo? geo;
  final ProviderResolveResult? provider;
  final bool loading;
  final bool geoEnabled;
  final bool hasPublicIp;
  final String regionFallback;

  String get cityOrRegion {
    final city = geo?.city?.trim() ?? '';
    if (city.isNotEmpty) return city;
    return regionFallback;
  }

  /// Formatted summary: `City · Provider · ASN` (missing parts omitted).
  String get displayLine {
    final parts = <String>[
      if (cityOrRegion.isNotEmpty) cityOrRegion,
      if (provider != null && provider!.displayName.isNotEmpty)
        provider!.displayName,
      if (geo?.asn != null && geo!.asn!.isNotEmpty) geo!.asn!,
    ];
    if (parts.isEmpty) return loading ? '查询中…' : '';
    return parts.join(' · ');
  }

  /// Whether there is enough context to show the provider detail sheet.
  bool get hasAnyInfo =>
      displayLine.isNotEmpty || hasPublicIp || provider != null || geo != null;
}

class _ProviderEntry {
  const _ProviderEntry(this.name, this.keywords);

  final String name;
  final List<String> keywords;
}

class _NormalizedText {
  const _NormalizedText(this.spaced, this.compact);

  final String spaced;
  final String compact;
}

class _ProviderBackoff {
  const _ProviderBackoff(this.failures, this.blockedUntilMs);

  final int failures;
  final int blockedUntilMs;
}

final _ipv4PartRegex = RegExp(r'^(?:0|[1-9]\d{0,2})$');
final _asnPrefixRegex = RegExp(r'^AS\d+\s*', caseSensitive: false);
final _asnTokenRegex = RegExp(r'^AS\d+', caseSensitive: false);
final _asnDigitsRegex = RegExp(r'\d+');
final _nonAlnumRegex = RegExp(r'[^a-z0-9\u4e00-\u9fff]+');
final _companySuffixRegex = RegExp(
  r'\b(?:llc|ltd|limited|inc|incorporated|gmbh|sas|bv|bhd|co|corp|corporation|company|pte|plc|sa|srl|sro|oy|ab|ag|kg)\b',
);
final _spaceRegex = RegExp(r'\s+');
final _asciiWordRegex = RegExp(r'^[a-z0-9]+$');

String? _pickString(List<dynamic> values) {
  for (final v in values) {
    if (v is String) {
      final t = v.trim();
      if (t.isNotEmpty) return t;
    }
  }
  return null;
}

double? _toFinite(dynamic value) {
  final n = value is num
      ? value.toDouble()
      : (value is String ? double.tryParse(value.trim()) : null);
  return n != null && n.isFinite ? n : null;
}

String? _formatAsn(dynamic value) {
  if (value is num && value.isFinite && value > 0) {
    return 'AS${value.toInt()}';
  }
  if (value is String) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final digits = _asnDigitsRegex.firstMatch(trimmed)?.group(0);
    if (digits != null) return 'AS$digits';
  }
  return null;
}

bool _isPublicIpv4Bytes(int a, int b, int c) {
  return !(a == 0 ||
      a == 10 ||
      a == 127 ||
      a >= 224 ||
      (a == 100 && b >= 64 && b <= 127) ||
      (a == 169 && b == 254) ||
      (a == 172 && b >= 16 && b <= 31) ||
      (a == 192 &&
          ((b == 0 && (c == 0 || c == 2)) ||
              (b == 88 && c == 99) ||
              b == 168)) ||
      (a == 198 && (b == 18 || b == 19 || (b == 51 && c == 100))) ||
      (a == 203 && b == 0 && c == 113));
}

/// Returns true only for globally routable IPv4/IPv6 literals suitable for
/// external IP Geo lookup (automatically rejects masked guest IPs like
/// `1.*.*.*` and private/CGNAT/loopback/documentation ranges).
bool isPublicIp(String raw) {
  final ip = raw.trim();
  if (ip.isEmpty || ip.contains('*')) return false;

  final v4Parts = ip.split('.');
  if (v4Parts.length == 4 && !ip.contains(':')) {
    final nums = <int>[];
    for (final p in v4Parts) {
      if (!_ipv4PartRegex.hasMatch(p)) return false;
      final n = int.tryParse(p);
      if (n == null || n > 255) return false;
      nums.add(n);
    }
    return _isPublicIpv4Bytes(nums[0], nums[1], nums[2]);
  }

  final literal = ip.startsWith('[') && ip.endsWith(']')
      ? ip.substring(1, ip.length - 1)
      : ip;
  if (!literal.contains(':')) return false;

  final parsed = InternetAddress.tryParse(literal);
  if (parsed == null || parsed.type != InternetAddressType.IPv6) return false;
  final bytes = parsed.rawAddress;
  if (bytes.length != 16) return false;

  // Handle IPv4-mapped IPv6 addresses (::ffff:a.b.c.d)
  var isV4Mapped = true;
  for (var i = 0; i < 10; i++) {
    if (bytes[i] != 0) {
      isV4Mapped = false;
      break;
    }
  }
  if (isV4Mapped && bytes[10] == 0xFF && bytes[11] == 0xFF) {
    return _isPublicIpv4Bytes(bytes[12], bytes[13], bytes[14]);
  }

  // Global unicast 2000::/3 excluding IETF protocol/docs/6to4/3fff::/20.
  final first = (bytes[0] << 8) | bytes[1];
  final second = (bytes[2] << 8) | bytes[3];
  return (first & 0xE000) == 0x2000 &&
      !(first == 0x2001 && (second < 0x0200 || second == 0x0DB8)) &&
      first != 0x2002 &&
      !(first == 0x3FFF && second < 0x1000);
}

/// Strips a leading `AS12345 ` prefix from an organization string (e.g. from ipinfo.io).
String cleanProviderOrg(String org) =>
    org.replaceFirst(_asnPrefixRegex, '').trim();

/// Maps a Komari region flag or ISO code to a readable English name as city fallback.
String regionEnglishFallback(String? rawRegion) {
  final code = KomariFormatters.normalizeRegionCode(rawRegion);
  if (code.isEmpty || code == 'OTHER') return '';
  return _regionEnglishNames[code] ?? code;
}

const Map<String, String> _regionEnglishNames = {
  'US': 'United States',
  'HK': 'Hong Kong',
  'JP': 'Japan',
  'SG': 'Singapore',
  'DE': 'Germany',
  'MY': 'Malaysia',
  'CN': 'China',
  'TW': 'Taiwan',
  'KR': 'South Korea',
  'GB': 'United Kingdom',
  'FR': 'France',
  'NL': 'Netherlands',
  'CA': 'Canada',
  'AU': 'Australia',
  'RU': 'Russia',
  'IN': 'India',
  'TH': 'Thailand',
  'VN': 'Vietnam',
  'PH': 'Philippines',
  'ID': 'Indonesia',
  'TR': 'Turkey',
  'IT': 'Italy',
  'ES': 'Spain',
  'PL': 'Poland',
  'SE': 'Sweden',
  'NO': 'Norway',
  'FI': 'Finland',
  'CH': 'Switzerland',
  'AT': 'Austria',
  'BE': 'Belgium',
  'IE': 'Ireland',
  'LU': 'Luxembourg',
  'CZ': 'Czechia',
  'RO': 'Romania',
  'BG': 'Bulgaria',
  'UA': 'Ukraine',
  'BR': 'Brazil',
  'AR': 'Argentina',
  'CL': 'Chile',
  'MX': 'Mexico',
  'ZA': 'South Africa',
  'AE': 'United Arab Emirates',
  'IL': 'Israel',
  'NZ': 'New Zealand',
  'MO': 'Macao',
  'KH': 'Cambodia',
  'KZ': 'Kazakhstan',
  'PT': 'Portugal',
  'DK': 'Denmark',
  'HU': 'Hungary',
  'LT': 'Lithuania',
  'LV': 'Latvia',
  'EE': 'Estonia',
  'MD': 'Moldova',
  'IS': 'Iceland',
};

/// Built-in provider keyword list inspired by `komari-theme-Glassmorphism`.
const List<_ProviderEntry> _providerDb = [
  _ProviderEntry('Vultr', ['vultr', 'choopa', 'constant']),
  _ProviderEntry('Akamai (Linode)', ['linode', 'akamai']),
  _ProviderEntry('DigitalOcean', ['digitalocean', 'digital ocean']),
  _ProviderEntry('Amazon AWS', ['amazon web services', 'amazon', 'aws']),
  _ProviderEntry('Google Cloud', ['google cloud', 'google', 'gcp']),
  _ProviderEntry('Microsoft Azure', ['microsoft', 'azure']),
  _ProviderEntry('Cloudflare', ['cloudflare']),
  _ProviderEntry('Hetzner', ['hetzner']),
  _ProviderEntry('OVHcloud', ['ovhcloud', 'ovh']),
  _ProviderEntry('Contabo', ['contabo']),
  _ProviderEntry('Oracle Cloud', ['oracle']),
  _ProviderEntry('IBM Cloud', ['softlayer', 'ibm']),
  _ProviderEntry('Scaleway', ['scaleway', 'iliad', 'online sas']),
  _ProviderEntry('腾讯云', ['tencent', 'qcloud', '腾讯云']),
  _ProviderEntry('阿里云', ['alibaba', 'aliyun', '阿里云']),
  _ProviderEntry('华为云', ['huawei', '华为云']),
  _ProviderEntry('China Mobile (CMI)', ['china mobile', 'cmi']),
  _ProviderEntry('China Unicom', ['china unicom', 'unicom', 'cuii']),
  _ProviderEntry('China Telecom', ['china telecom', 'chinanet', 'ctg']),
  _ProviderEntry('RackNerd', ['racknerd', 'rack nerd']),
  _ProviderEntry('GreenCloudVPS', ['greencloudvps', 'greencloud', 'green cloud']),
  _ProviderEntry('HostHatch', ['hosthatch', 'host hatch']),
  _ProviderEntry('HostDare', ['hostdare', 'host dare']),
  _ProviderEntry('VirMach', ['virmach', 'vir mach']),
  _ProviderEntry('Servarica', ['servarica']),
  _ProviderEntry('ByteVirt', ['bytevirt', 'byte virt']),
  _ProviderEntry('SpartanHost', ['spartanhost', 'spartan host']),
  _ProviderEntry('LightNode', ['lightnode', 'light node']),
  _ProviderEntry('Netcup', ['netcup']),
  _ProviderEntry('Time4VPS', ['time4vps', 'time 4 vps']),
  _ProviderEntry('Aeza', ['aeza']),
  _ProviderEntry('PQ.Hosting', ['pq.hosting', 'pqhosting', 'pq hosting']),
  _ProviderEntry('V.PS (xTom)', ['xtom', 'x tom', 'v.ps', 'vps.hosting']),
  _ProviderEntry('DMIT', ['dmit']),
  _ProviderEntry('Akile', ['akile']),
  _ProviderEntry('Misaka', ['misaka']),
  _ProviderEntry('Cloudie', ['cloudie']),
  _ProviderEntry('GigsGigsCloud', ['gigsgigscloud', 'gigsgigs', 'gigs gigs cloud']),
  _ProviderEntry('Evolution Host', ['evolution host', 'evolutionhost']),
  _ProviderEntry('NexusBytes', ['nexusbytes', 'nexus bytes']),
  _ProviderEntry('HostSlick', ['hostslick', 'host slick']),
  _ProviderEntry('BuyVM', ['frantech', 'buyvm', 'buy vm']),
  _ProviderEntry('BandwagonHost', ['bandwagonhost', 'bandwagon host', 'it7']),
  _ProviderEntry('ColoCrossing', ['colocrossing', 'colo crossing']),
  _ProviderEntry('Path.net', ['path.net', 'pathnet']),
  _ProviderEntry('Alice Networks', ['alice networks', 'alice']),
  _ProviderEntry('Psychz Networks', ['psychz']),
  _ProviderEntry('M247', ['m247']),
  _ProviderEntry('Zenlayer', ['zenlayer']),
  _ProviderEntry('Leaseweb', ['leaseweb']),
  _ProviderEntry('Gcore', ['g-core', 'gcore']),
  _ProviderEntry('Kamatera', ['kamatera']),
  _ProviderEntry('Clouvider', ['clouvider']),
  _ProviderEntry('InterServer', ['interserver', 'inter server']),
  _ProviderEntry('CloudCone', ['cloudcone', 'cloud cone']),
  _ProviderEntry('Crunchbits', ['crunchbits', 'crunch bits']),
  _ProviderEntry('AlphaVPS', ['alphavps', 'alpha vps']),
  _ProviderEntry('WebHorizon', ['webhorizon', 'web horizon']),
  _ProviderEntry('TerraHost', ['terrahost', 'terra host']),
  _ProviderEntry('Advin Servers', ['advin servers', 'advin']),
  _ProviderEntry('DataPacket', ['datapacket', 'data packet']),
  _ProviderEntry('Hivelocity', ['hivelocity', 'hive velocity']),
  _ProviderEntry('WorldStream', ['worldstream', 'world stream']),
  _ProviderEntry('HostPapa', ['hostpapa']),
  _ProviderEntry('Hytron', ['hytron', 'hinet']),
  _ProviderEntry('Hurricane Electric', ['hurricane electric', 'he.net']),
];

const Map<String, String> _asnProviderDb = {
  'AS36352': 'ColoCrossing',
  'AS53667': 'FranTech (BuyVM)',
  'AS20473': 'Vultr (Choopa)',
  'AS14061': 'DigitalOcean',
  'AS24940': 'Hetzner',
  'AS16276': 'OVHcloud',
  'AS63949': 'Akamai (Linode)',
  'AS13335': 'Cloudflare',
  'AS51167': 'Contabo',
  'AS9009': 'M247',
  'AS8100': 'ColoCrossing',
  'AS35916': 'Multacom',
  'AS60068': 'Datacamp',
  'AS62240': 'Clouvider',
  'AS47890': 'UNMANAGED LTD',
  'AS212027': 'YxVM',
};

_NormalizedText _normalizeText(String value) {
  final spaced = value
      .replaceFirst(_asnPrefixRegex, '')
      .toLowerCase()
      .replaceAll(_nonAlnumRegex, ' ')
      .replaceAll(_companySuffixRegex, ' ')
      .replaceAll(_spaceRegex, ' ')
      .trim();
  return _NormalizedText(spaced, spaced.replaceAll(' ', ''));
}

bool _matchesKeyword(String rawLower, _NormalizedText text, String keyword) {
  final kwLower = keyword.toLowerCase();
  // Dotted domain tokens like "v.ps" or "he.net" must match with literal dot
  // so generic words like "VPS" in node names never false-positive as V.PS.
  if (kwLower.contains('.')) {
    final escaped = RegExp.escape(kwLower);
    return RegExp('(^|[^a-z0-9])$escaped([^a-z0-9]|\$)').hasMatch(rawLower);
  }

  final normKw = _normalizeText(keyword);
  if (normKw.spaced.isEmpty) return false;

  // Short pure-ASCII tokens (e.g. "aws", "ovh", "ibm", "gcp", "cmi", "it7")
  // require word boundaries on spaced text to avoid matching inside other words.
  if (_asciiWordRegex.hasMatch(normKw.spaced) && normKw.spaced.length <= 4) {
    final escaped = RegExp.escape(normKw.spaced);
    return RegExp('\\b$escaped\\b').hasMatch(text.spaced);
  }

  return text.spaced.contains(normKw.spaced) ||
      (normKw.compact.isNotEmpty && text.compact.contains(normKw.compact));
}

ProviderMatch? _detectProviderInText(String raw, ProviderMatchSource source) {
  if (raw.trim().isEmpty) return null;
  final rawLower = raw.toLowerCase();
  final normalized = _normalizeText(raw);
  if (normalized.spaced.isEmpty) return null;

  for (final entry in _providerDb) {
    for (final kw in entry.keywords) {
      if (_matchesKeyword(rawLower, normalized, kw)) {
        return ProviderMatch(name: entry.name, source: source, matched: kw);
      }
    }
  }
  return null;
}

ProviderMatch? _detectProviderByAsn(String? asn) {
  final key = _formatAsn(asn);
  if (key == null) return null;
  final mapped = _asnProviderDb[key];
  if (mapped == null) return null;
  return ProviderMatch(
    name: mapped,
    source: ProviderMatchSource.asn,
    matched: key,
  );
}

bool _isSameProviderName(String a, String b) =>
    _normalizeText(a).compact == _normalizeText(b).compact;

/// Resolves seller (from node name/remarks/tags/group) and network (from IP ASN/Org).
ProviderResolveResult? resolveProviderInfo({
  String? metadata,
  String? org,
  String? asn,
}) {
  final seller = metadata != null
      ? _detectProviderInText(metadata, ProviderMatchSource.metadata)
      : null;
  final byAsn = _detectProviderByAsn(asn);
  final byOrg = org != null
      ? _detectProviderInText(org, ProviderMatchSource.org)
      : null;
  final cleanedOrg = org != null ? cleanProviderOrg(org) : '';
  final fallbackOrg = cleanedOrg.isNotEmpty
      ? ProviderMatch(
          name: cleanedOrg,
          source: ProviderMatchSource.fallbackOrg,
        )
      : null;
  final network = byAsn ?? byOrg ?? fallbackOrg;
  final primary = seller ?? network;
  if (primary == null) return null;

  final shouldShowNetwork =
      seller != null &&
      network != null &&
      !_isSameProviderName(seller.name, network.name);
  final displayName = shouldShowNetwork
      ? '${seller.name} / ${network.name}'
      : primary.name;

  return ProviderResolveResult(
    primaryName: primary.name,
    displayName: displayName,
    seller: seller,
    network: network,
  );
}

class _GeoSourceSpec {
  const _GeoSourceSpec(this.id, this.lookup);

  final String id;
  final Future<IpGeoInfo?> Function(String ip) lookup;
}

/// Resolves node city, provider organization and ASN via a 4-source HTTPS
/// fallback chain (`ip.sb` -> `ipinfo.io` -> `ipwho.is` -> `ipapi.co`), with
/// 30-day persistent caching, 10-minute negative caching, exponential backoff
/// per failing source, and in-flight request deduplication.
class NodeProviderService {
  NodeProviderService(this._cache, [Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
              headers: const {'Accept': 'application/json'},
            ),
          );

  static const int _cacheVersion = 1;
  static const Duration _positiveTtl = Duration(days: 30);
  static const Duration _negativeTtl = Duration(minutes: 10);
  static const int _backoffBaseMs = 60 * 1000;
  static const int _backoffMaxMs = 30 * 60 * 1000;

  static const List<String> defaultProviderLabels = [
    'api.ip.sb',
    'ipinfo.io',
    'ipwho.is',
    'ipapi.co',
  ];

  final SnapshotCache _cache;
  final Dio _dio;

  final Map<String, IpGeoInfo> _memoryCache = {};
  final Map<String, Future<IpGeoInfo?>> _inflight = {};
  final Map<String, _ProviderBackoff> _backoffs = {};

  /// Returns candidate globally routable IPs for [node] (`ipv4` then `ipv6`).
  static List<String> publicIpsOf(NodeInfo node) {
    final ips = <String>[];
    for (final raw in [node.ipv4, node.ipv6]) {
      final t = raw.trim();
      if (isPublicIp(t)) ips.add(t);
    }
    return ips;
  }

  static String _metadataTextOf(NodeInfo node) => [
    node.name,
    node.publicRemark,
    node.remark,
    node.tags,
    node.group,
  ].where((s) => s.trim().isNotEmpty).join(' ');

  /// Builds immediate metadata using in-memory / persisted cache plus offline
  /// keyword matching (never performs network I/O).
  NodeProviderMetadata buildInstantMetadata(
    NodeInfo node, {
    required bool allowGeoLookup,
  }) {
    final ips = publicIpsOf(node);
    final hasPublic = ips.isNotEmpty;
    IpGeoInfo? cachedGeo;
    var needsFetch = false;

    if (allowGeoLookup && hasPublic) {
      var sawFreshNegative = false;
      for (final ip in ips) {
        final hit = _readCached(ip);
        if (hit != null && !hit.negative && hit.geo != null) {
          cachedGeo = hit.geo!.copyWith(queriedIp: ip, fromCache: true);
          break;
        }
        if (hit != null && hit.negative) {
          sawFreshNegative = true;
        }
      }
      needsFetch = cachedGeo == null && !sawFreshNegative;
    }

    return buildMetadata(
      node,
      geo: cachedGeo,
      loading: needsFetch,
      geoEnabled: allowGeoLookup,
      hasPublicIp: hasPublic,
    );
  }

  /// Combines [node] fields and optional [geo] into a [NodeProviderMetadata].
  NodeProviderMetadata buildMetadata(
    NodeInfo node, {
    required IpGeoInfo? geo,
    required bool loading,
    required bool geoEnabled,
    required bool hasPublicIp,
  }) {
    final provider = resolveProviderInfo(
      metadata: _metadataTextOf(node),
      org: geo?.org,
      asn: geo?.asn,
    );
    return NodeProviderMetadata(
      geo: geo,
      provider: provider,
      loading: loading,
      geoEnabled: geoEnabled,
      hasPublicIp: hasPublicIp,
      regionFallback: regionEnglishFallback(node.region),
    );
  }

  /// Resolves [node]'s first public IP (`ipv4` then `ipv6`) via cache or network.
  Future<NodeProviderMetadata> resolveNode(
    NodeInfo node, {
    required bool allowGeoLookup,
    bool forceRefresh = false,
  }) async {
    final ips = publicIpsOf(node);
    final hasPublic = ips.isNotEmpty;
    IpGeoInfo? geo;
    if (allowGeoLookup && hasPublic) {
      for (final ip in ips) {
        final found = await lookupIpGeo(ip, forceRefresh: forceRefresh);
        if (found != null) {
          geo = found;
          break;
        }
      }
    }
    return buildMetadata(
      node,
      geo: geo,
      loading: false,
      geoEnabled: allowGeoLookup,
      hasPublicIp: hasPublic,
    );
  }

  /// Queries a single public IP literal with cache, dedup and provider fallback.
  Future<IpGeoInfo?> lookupIpGeo(
    String rawIp, {
    bool forceRefresh = false,
  }) async {
    final ip = rawIp.trim();
    if (!isPublicIp(ip)) return null;

    if (!forceRefresh) {
      final cached = _readCached(ip);
      if (cached != null) {
        return cached.negative ? null : cached.geo?.copyWith(queriedIp: ip);
      }
    }

    final running = _inflight[ip];
    if (running != null) return running;

    final task = _fetchFromFallbackChain(ip);
    _inflight[ip] = task;
    try {
      return await task;
    } finally {
      _inflight.remove(ip);
    }
  }

  /// Clears all persisted and in-memory IP Geo cache entries and provider backoffs.
  Future<int> clearCache() async {
    _memoryCache.clear();
    _backoffs.clear();
    return _cache.clearIpGeoCache();
  }

  ({IpGeoInfo? geo, bool negative})? _readCached(String ip) {
    final mem = _memoryCache[ip];
    if (mem != null) {
      return (geo: mem.copyWith(fromCache: true), negative: false);
    }
    final raw = _cache.loadIpGeo(ip);
    if (raw == null) return null;
    if (raw['v'] != _cacheVersion) return null;
    final updatedAt = (raw['at'] as num?)?.toInt();
    if (updatedAt == null) return null;

    final negative = raw['neg'] == true;
    final ttl = negative ? _negativeTtl : _positiveTtl;
    final ageMs = DateTime.now().millisecondsSinceEpoch - updatedAt;
    if (ageMs < 0 || ageMs > ttl.inMilliseconds) return null;

    if (negative) return (geo: null, negative: true);
    final geoMap = raw['geo'];
    if (geoMap is! Map) return null;
    final geo = IpGeoInfo.fromJson(Map<String, dynamic>.from(geoMap));
    if (!geo.hasUsefulInfo) return null;
    _memoryCache[ip] = geo;
    return (geo: geo, negative: false);
  }

  Future<void> _writePositive(String ip, IpGeoInfo geo) async {
    _memoryCache[ip] = geo;
    await _cache.saveIpGeo(ip, {
      'v': _cacheVersion,
      'at': DateTime.now().millisecondsSinceEpoch,
      'neg': false,
      'geo': geo.toJson(),
    });
  }

  Future<void> _writeNegative(String ip) async {
    await _cache.saveIpGeo(ip, {
      'v': _cacheVersion,
      'at': DateTime.now().millisecondsSinceEpoch,
      'neg': true,
    });
  }

  List<_GeoSourceSpec> _orderedSources() {
    final all = <_GeoSourceSpec>[
      _GeoSourceSpec('ip.sb', _fromIpSb),
      _GeoSourceSpec('ipinfo.io', _fromIpinfo),
      _GeoSourceSpec('ipwho.is', _fromIpwhois),
      _GeoSourceSpec('ipapi.co', _fromIpapiCo),
    ];
    final now = DateTime.now().millisecondsSinceEpoch;
    final available = all
        .where((s) => (_backoffs[s.id]?.blockedUntilMs ?? 0) <= now)
        .toList();
    return available.isNotEmpty ? available : all;
  }

  void _markFailure(String id) {
    final prev = _backoffs[id];
    final failures = (prev?.failures ?? 0) + 1;
    final exp = math.min(failures - 1, 5);
    final delay = math.min(_backoffBaseMs * (1 << exp), _backoffMaxMs);
    _backoffs[id] = _ProviderBackoff(
      failures,
      DateTime.now().millisecondsSinceEpoch + delay,
    );
  }

  Future<IpGeoInfo?> _fetchFromFallbackChain(String ip) async {
    for (final spec in _orderedSources()) {
      try {
        final geo = await spec.lookup(ip);
        if (geo != null && geo.hasUsefulInfo) {
          _backoffs.remove(spec.id);
          final resolved = geo.copyWith(queriedIp: ip, fromCache: false);
          await _writePositive(ip, resolved);
          return resolved;
        }
        _markFailure(spec.id);
      } catch (_) {
        _markFailure(spec.id);
      }
    }
    await _writeNegative(ip);
    return null;
  }

  Future<Map<String, dynamic>?> _getJson(String url) async {
    final res = await _dio.get<dynamic>(
      url,
      options: Options(
        responseType: ResponseType.json,
        validateStatus: (code) => code != null && code >= 200 && code < 300,
      ),
    );
    final data = res.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    if (data is String && data.trim().startsWith('{')) {
      final decoded = jsonDecode(data);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    }
    return null;
  }

  Future<IpGeoInfo?> _fromIpSb(String ip) async {
    final encoded = Uri.encodeComponent(ip);
    final d = await _getJson('https://api.ip.sb/geoip/$encoded');
    if (d == null) return null;
    return IpGeoInfo(
      city: _pickString([d['city'], d['region'], d['country']]),
      countryCode: _pickString([d['country_code']]),
      org: _pickString([d['organization'], d['asn_organization'], d['isp']]),
      asn: _formatAsn(d['asn']),
      lat: _toFinite(d['latitude']),
      lng: _toFinite(d['longitude']),
      source: 'ip.sb',
      queriedIp: ip,
    );
  }

  Future<IpGeoInfo?> _fromIpinfo(String ip) async {
    final encoded = Uri.encodeComponent(ip);
    final d = await _getJson('https://ipinfo.io/$encoded/json');
    if (d == null || d['bogon'] == true) return null;
    double? lat;
    double? lng;
    if (d['loc'] is String) {
      final parts = (d['loc'] as String).split(',');
      if (parts.length == 2) {
        lat = _toFinite(parts[0]);
        lng = _toFinite(parts[1]);
      }
    }
    final org = _pickString([d['org']]);
    final asnMatch = org != null
        ? _asnTokenRegex.firstMatch(org)?.group(0)
        : null;
    return IpGeoInfo(
      city: _pickString([d['city'], d['region']]),
      countryCode: _pickString([d['country']]),
      org: org,
      asn: _formatAsn(asnMatch),
      lat: lat,
      lng: lng,
      source: 'ipinfo.io',
      queriedIp: ip,
    );
  }

  Future<IpGeoInfo?> _fromIpwhois(String ip) async {
    final encoded = Uri.encodeComponent(ip);
    final d = await _getJson('https://ipwho.is/$encoded');
    if (d == null || d['success'] == false) return null;
    final conn = d['connection'] is Map
        ? Map<String, dynamic>.from(d['connection'] as Map)
        : const <String, dynamic>{};
    return IpGeoInfo(
      city: _pickString([d['city'], d['region'], d['country']]),
      countryCode: _pickString([d['country_code']]),
      org: _pickString([conn['org'], conn['isp']]),
      asn: _formatAsn(conn['asn']),
      lat: _toFinite(d['latitude']),
      lng: _toFinite(d['longitude']),
      source: 'ipwho.is',
      queriedIp: ip,
    );
  }

  Future<IpGeoInfo?> _fromIpapiCo(String ip) async {
    final encoded = Uri.encodeComponent(ip);
    final d = await _getJson('https://ipapi.co/$encoded/json/');
    if (d == null || d['error'] == true) return null;
    return IpGeoInfo(
      city: _pickString([d['city'], d['region'], d['country_name']]),
      countryCode: _pickString([d['country_code']]),
      org: _pickString([d['org']]),
      asn: _formatAsn(d['asn']),
      lat: _toFinite(d['latitude']),
      lng: _toFinite(d['longitude']),
      source: 'ipapi.co',
      queriedIp: ip,
    );
  }
}
