import '../../core/utils/formatters.dart';

class PublicSiteInfo {
  const PublicSiteInfo({
    required this.sitename,
    required this.description,
    required this.privateSite,
    required this.theme,
    required this.oauthEnabled,
    required this.disablePasswordLogin,
    this.raw = const {},
  });

  final String sitename;
  final String description;
  final bool privateSite;
  final String theme;
  final bool oauthEnabled;
  final bool disablePasswordLogin;
  final Map<String, dynamic> raw;

  factory PublicSiteInfo.fromJson(Map<String, dynamic> json) => PublicSiteInfo(
    sitename: (json['sitename'] ?? json['site_name'] ?? 'Komari').toString(),
    description: (json['description'] ?? '').toString(),
    privateSite: json['private_site'] == true,
    theme: (json['theme'] ?? 'default').toString(),
    oauthEnabled: json['oauth_enable'] == true || json['oauth_enabled'] == true,
    disablePasswordLogin: json['disable_password_login'] == true,
    raw: json,
  );

  Map<String, dynamic> toJson() => {
    'sitename': sitename,
    'description': description,
    'private_site': privateSite,
    'theme': theme,
    'oauth_enable': oauthEnabled,
    'disable_password_login': disablePasswordLogin,
  };
}

class UserMe {
  const UserMe({
    required this.username,
    required this.loggedIn,
    this.uuid = '',
    this.twoFaEnabled = false,
    this.ssoType = '',
    this.ssoId = '',
  });

  static const guest = UserMe(username: 'Guest', loggedIn: false);

  final String username;
  final bool loggedIn;
  final String uuid;
  final bool twoFaEnabled;
  final String ssoType;
  final String ssoId;

  bool get isAdmin => loggedIn && ssoType != 'client';
  bool get isApiKey => loggedIn && username == 'api_key';

  factory UserMe.fromJson(Map<String, dynamic> json) {
    final loggedIn = json['logged_in'] == true;
    final uname = (json['username'] ?? '').toString().trim();
    return UserMe(
      username: uname.isEmpty ? (loggedIn ? 'Admin' : 'Guest') : uname,
      loggedIn: loggedIn,
      uuid: (json['uuid'] ?? '').toString(),
      twoFaEnabled: json['2fa_enabled'] == true,
      ssoType: (json['sso_type'] ?? '').toString(),
      ssoId: (json['sso_id'] ?? '').toString(),
    );
  }
}

class ServerVersion {
  const ServerVersion({required this.version, this.hash = ''});

  final String version;
  final String hash;

  factory ServerVersion.fromJson(Map<String, dynamic> json) => ServerVersion(
    version: (json['version'] ?? '').toString(),
    hash: (json['hash'] ?? '').toString(),
  );
}

/// Static + billing metadata matching `database/models/models.go` `Client`.
class NodeInfo {
  const NodeInfo({
    required this.uuid,
    required this.name,
    this.cpuName = '',
    this.virtualization = '',
    this.arch = '',
    this.cpuCores = 0,
    this.cpuPhysicalCores = 0,
    this.os = '',
    this.kernelVersion = '',
    this.gpuName = '',
    this.ipv4 = '',
    this.ipv6 = '',
    this.region = '',
    this.remark = '',
    this.publicRemark = '',
    this.memTotal = 0,
    this.swapTotal = 0,
    this.diskTotal = 0,
    this.version = '',
    this.weight = 0,
    this.price = 0,
    this.billingCycle = 0,
    this.autoRenewal = false,
    this.currency = r'$',
    this.expiredAt,
    this.group = '',
    this.tags = '',
    this.hidden = false,
    this.trafficLimit = 0,
    this.trafficLimitType = 'max',
    this.token = '',
  });

  final String uuid;
  final String name;
  final String cpuName;
  final String virtualization;
  final String arch;
  final int cpuCores;
  final int cpuPhysicalCores;
  final String os;
  final String kernelVersion;
  final String gpuName;
  final String ipv4;
  final String ipv6;
  final String region;
  final String remark;
  final String publicRemark;
  final int memTotal;
  final int swapTotal;
  final int diskTotal;
  final String version;
  final int weight;
  final double price;
  final int billingCycle;
  final bool autoRenewal;
  final String currency;
  final DateTime? expiredAt;
  final String group;
  final String tags;
  final bool hidden;
  final int trafficLimit;
  final String trafficLimitType;
  final String token;

  String get regionCode => KomariFormatters.normalizeRegionCode(region);
  String get flagEmoji => KomariFormatters.regionFlagEmoji(region);
  List<String> get tagList => tags
      .split(';')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList(growable: false);

  /// Annualized cost in node's native currency if `price > 0`.
  double get monthlyCost {
    if (price <= 0) return 0;
    if (billingCycle <= 0) return price;
    return price * (30.0 / billingCycle);
  }

  factory NodeInfo.fromJson(Map<String, dynamic> json, {String? fallbackUuid}) {
    final uuid = (json['uuid'] ?? fallbackUuid ?? '').toString();
    return NodeInfo(
      uuid: uuid,
      name: (json['name'] ?? uuid).toString(),
      cpuName: (json['cpu_name'] ?? '').toString(),
      virtualization: (json['virtualization'] ?? '').toString(),
      arch: (json['arch'] ?? '').toString(),
      cpuCores: KomariFormatters.toInt(json['cpu_cores']),
      cpuPhysicalCores: KomariFormatters.toInt(json['cpu_physical_cores']),
      os: (json['os'] ?? '').toString(),
      kernelVersion: (json['kernel_version'] ?? '').toString(),
      gpuName: (json['gpu_name'] ?? '').toString(),
      ipv4: (json['ipv4'] ?? '').toString(),
      ipv6: (json['ipv6'] ?? '').toString(),
      region: (json['region'] ?? '').toString(),
      remark: (json['remark'] ?? '').toString(),
      publicRemark: (json['public_remark'] ?? '').toString(),
      memTotal: KomariFormatters.toInt(json['mem_total']),
      swapTotal: KomariFormatters.toInt(json['swap_total']),
      diskTotal: KomariFormatters.toInt(json['disk_total']),
      version: (json['version'] ?? '').toString(),
      weight: KomariFormatters.toInt(json['weight']),
      price: KomariFormatters.toDouble(json['price']),
      billingCycle: KomariFormatters.toInt(json['billing_cycle']),
      autoRenewal: json['auto_renewal'] == true,
      currency: (json['currency'] ?? r'$').toString(),
      expiredAt: KomariFormatters.parseDate(json['expired_at']),
      group: (json['group'] ?? '').toString(),
      tags: (json['tags'] ?? '').toString(),
      hidden: json['hidden'] == true,
      trafficLimit: KomariFormatters.toInt(json['traffic_limit']),
      trafficLimitType: (json['traffic_limit_type'] ?? 'max').toString(),
      token: (json['token'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'uuid': uuid,
    'name': name,
    'cpu_name': cpuName,
    'virtualization': virtualization,
    'arch': arch,
    'cpu_cores': cpuCores,
    'cpu_physical_cores': cpuPhysicalCores,
    'os': os,
    'kernel_version': kernelVersion,
    'gpu_name': gpuName,
    if (ipv4.isNotEmpty) 'ipv4': ipv4,
    if (ipv6.isNotEmpty) 'ipv6': ipv6,
    'region': region,
    if (remark.isNotEmpty) 'remark': remark,
    if (publicRemark.isNotEmpty) 'public_remark': publicRemark,
    'mem_total': memTotal,
    'swap_total': swapTotal,
    'disk_total': diskTotal,
    if (version.isNotEmpty) 'version': version,
    'weight': weight,
    'price': price,
    'billing_cycle': billingCycle,
    'auto_renewal': autoRenewal,
    'currency': currency,
    if (expiredAt != null) 'expired_at': expiredAt!.toUtc().toIso8601String(),
    'group': group,
    'tags': tags,
    'hidden': hidden,
    'traffic_limit': trafficLimit,
    'traffic_limit_type': trafficLimitType,
  };
}

/// 1-hour cached ping summary embedded inside `common:getNodesLatestStatus`.
class PingStat {
  const PingStat({
    required this.taskId,
    required this.name,
    required this.latest,
    required this.avg,
    required this.tail,
    required this.loss,
    required this.min,
    required this.max,
  });

  final String taskId;
  final String name;
  final int latest;
  final int avg;
  final double tail;
  final double loss;
  final int min;
  final int max;

  factory PingStat.fromJson(String key, Map<String, dynamic> json) => PingStat(
    taskId: key,
    name: (json['name'] ?? '#$key').toString(),
    latest: KomariFormatters.toInt(json['latest'], -1),
    avg: KomariFormatters.toInt(json['avg']),
    tail: KomariFormatters.toDouble(json['tail']),
    loss: KomariFormatters.toDouble(json['loss']),
    min: KomariFormatters.toInt(json['min']),
    max: KomariFormatters.toInt(json['max']),
  );

  Map<String, dynamic> toJson() => {
    'name': name,
    'latest': latest,
    'avg': avg,
    'tail': tail,
    'loss': loss,
    'min': min,
    'max': max,
  };
}

/// Real-time telemetry snapshot supporting both RPC2 `recordLike` and WS `v2.Report`.
class NodeStatus {
  const NodeStatus({
    required this.uuid,
    this.time,
    this.cpu = 0,
    this.gpu = 0,
    this.ram = 0,
    this.ramTotal = 0,
    this.swap = 0,
    this.swapTotal = 0,
    this.load1 = 0,
    this.load5 = 0,
    this.load15 = 0,
    this.temp = 0,
    this.disk = 0,
    this.diskTotal = 0,
    this.netIn = 0,
    this.netOut = 0,
    this.netTotalUp = 0,
    this.netTotalDown = 0,
    this.trafficCycleMode = '',
    this.trafficCycleStart,
    this.trafficCycleEnd,
    this.trafficCalibrated = false,
    this.process = 0,
    this.connections = 0,
    this.connectionsUdp = 0,
    this.online = false,
    this.uptime = 0,
    this.ping = const {},
  });

  final String uuid;
  final DateTime? time;
  final double cpu;
  final double gpu;
  final int ram;
  final int ramTotal;
  final int swap;
  final int swapTotal;
  final double load1;
  final double load5;
  final double load15;
  final double temp;
  final int disk;
  final int diskTotal;

  /// Download speed in bytes/sec (`net_in`).
  final int netIn;

  /// Upload speed in bytes/sec (`net_out`).
  final int netOut;

  final int netTotalUp;
  final int netTotalDown;
  final String trafficCycleMode;
  final DateTime? trafficCycleStart;
  final DateTime? trafficCycleEnd;
  final bool trafficCalibrated;
  final int process;
  final int connections;
  final int connectionsUdp;
  final bool online;
  final int uptime;
  final Map<String, PingStat> ping;

  double ramPercent(int fallbackTotal) {
    final total = ramTotal > 0 ? ramTotal : fallbackTotal;
    if (total <= 0) return 0;
    return (ram / total * 100).clamp(0, 100);
  }

  double diskPercent(int fallbackTotal) {
    final total = diskTotal > 0 ? diskTotal : fallbackTotal;
    if (total <= 0) return 0;
    return (disk / total * 100).clamp(0, 100);
  }

  double get avgPingLatency {
    final vals = ping.values
        .map((p) => p.latest >= 0 ? p.latest : p.avg)
        .where((v) => v > 0)
        .toList();
    if (vals.isEmpty) return -1;
    return vals.reduce((a, b) => a + b) / vals.length;
  }

  double get avgPingLoss {
    if (ping.isEmpty) return 0;
    return ping.values.map((p) => p.loss).reduce((a, b) => a + b) / ping.length;
  }

  /// Parses flat JSON from `common:getNodesLatestStatus`.
  factory NodeStatus.fromRpcJson(String uuid, Map<String, dynamic> json) {
    final pingMap = <String, PingStat>{};
    final rawPing = json['ping'];
    if (rawPing is Map) {
      for (final entry in rawPing.entries) {
        if (entry.value is Map) {
          pingMap[entry.key.toString()] = PingStat.fromJson(
            entry.key.toString(),
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
    }
    return NodeStatus(
      uuid: (json['client'] ?? uuid).toString(),
      time: KomariFormatters.parseDate(json['time']),
      cpu: KomariFormatters.toDouble(json['cpu']),
      gpu: KomariFormatters.toDouble(json['gpu']),
      ram: KomariFormatters.toInt(json['ram']),
      ramTotal: KomariFormatters.toInt(json['ram_total']),
      swap: KomariFormatters.toInt(json['swap']),
      swapTotal: KomariFormatters.toInt(json['swap_total']),
      load1: KomariFormatters.toDouble(json['load']),
      load5: KomariFormatters.toDouble(json['load5']),
      load15: KomariFormatters.toDouble(json['load15']),
      temp: KomariFormatters.toDouble(json['temp']),
      disk: KomariFormatters.toInt(json['disk']),
      diskTotal: KomariFormatters.toInt(json['disk_total']),
      netIn: KomariFormatters.toInt(json['net_in']),
      netOut: KomariFormatters.toInt(json['net_out']),
      netTotalUp: KomariFormatters.toInt(json['net_total_up']),
      netTotalDown: KomariFormatters.toInt(json['net_total_down']),
      trafficCycleMode: (json['traffic_cycle_mode'] ?? '').toString(),
      trafficCycleStart: KomariFormatters.parseDate(json['traffic_cycle_start']),
      trafficCycleEnd: KomariFormatters.parseDate(json['traffic_cycle_end']),
      trafficCalibrated: json['traffic_calibrated'] == true,
      process: KomariFormatters.toInt(json['process']),
      connections: KomariFormatters.toInt(json['connections']),
      connectionsUdp: KomariFormatters.toInt(json['connections_udp']),
      online: json['online'] == true,
      uptime: KomariFormatters.toInt(json['uptime']),
      ping: pingMap,
    );
  }

  /// Parses nested `v2.Report` JSON from legacy `WS /api/clients`.
  factory NodeStatus.fromWsReport(
    String uuid,
    Map<String, dynamic> json, {
    required bool online,
    Map<String, PingStat> preservePing = const {},
  }) {
    final cpuMap = json['cpu'] is Map ? json['cpu'] as Map : const {};
    final ramMap = json['ram'] is Map ? json['ram'] as Map : const {};
    final swapMap = json['swap'] is Map ? json['swap'] as Map : const {};
    final loadMap = json['load'] is Map ? json['load'] as Map : const {};
    final diskMap = json['disk'] is Map ? json['disk'] as Map : const {};
    final netMap = json['network'] is Map ? json['network'] as Map : const {};
    final connMap =
        json['connections'] is Map ? json['connections'] as Map : const {};
    final gpuMap = json['gpu'] is Map ? json['gpu'] as Map : const {};

    final tcp = KomariFormatters.toInt(connMap['tcp']);
    final udp = KomariFormatters.toInt(connMap['udp']);

    return NodeStatus(
      uuid: uuid,
      time: KomariFormatters.parseDate(json['updated_at'] ?? json['time']),
      cpu: KomariFormatters.toDouble(cpuMap['usage'] ?? json['cpu']),
      gpu: KomariFormatters.toDouble(gpuMap['average_usage']),
      ram: KomariFormatters.toInt(ramMap['used']),
      ramTotal: KomariFormatters.toInt(ramMap['total']),
      swap: KomariFormatters.toInt(swapMap['used']),
      swapTotal: KomariFormatters.toInt(swapMap['total']),
      load1: KomariFormatters.toDouble(loadMap['load1']),
      load5: KomariFormatters.toDouble(loadMap['load5']),
      load15: KomariFormatters.toDouble(loadMap['load15']),
      disk: KomariFormatters.toInt(diskMap['used']),
      diskTotal: KomariFormatters.toInt(diskMap['total']),
      netIn: KomariFormatters.toInt(netMap['down']),
      netOut: KomariFormatters.toInt(netMap['up']),
      netTotalUp: KomariFormatters.toInt(netMap['totalUp']),
      netTotalDown: KomariFormatters.toInt(netMap['totalDown']),
      process: KomariFormatters.toInt(json['process']),
      connections: tcp + udp,
      connectionsUdp: udp,
      online: online,
      uptime: KomariFormatters.toInt(json['uptime']),
      ping: preservePing,
    );
  }

  Map<String, dynamic> toJson() => {
    'client': uuid,
    if (time != null) 'time': time!.toUtc().toIso8601String(),
    'cpu': cpu,
    'gpu': gpu,
    'ram': ram,
    'ram_total': ramTotal,
    'swap': swap,
    'swap_total': swapTotal,
    'load': load1,
    'load5': load5,
    'load15': load15,
    'temp': temp,
    'disk': disk,
    'disk_total': diskTotal,
    'net_in': netIn,
    'net_out': netOut,
    'net_total_up': netTotalUp,
    'net_total_down': netTotalDown,
    'traffic_cycle_mode': trafficCycleMode,
    if (trafficCycleStart != null)
      'traffic_cycle_start': trafficCycleStart!.toUtc().toIso8601String(),
    if (trafficCycleEnd != null)
      'traffic_cycle_end': trafficCycleEnd!.toUtc().toIso8601String(),
    'traffic_calibrated': trafficCalibrated,
    'process': process,
    'connections': connections,
    'connections_udp': connectionsUdp,
    'online': online,
    'uptime': uptime,
    'ping': ping.map((k, v) => MapEntry(k, v.toJson())),
  };
}

/// Time-series load point from `getRecords(type="load")`, `getNodeRecentStatus`, or `/api/records/load`.
class LoadRecord {
  const LoadRecord({
    required this.client,
    required this.time,
    this.cpu = 0,
    this.gpu = 0,
    this.ram = 0,
    this.ramTotal = 0,
    this.swap = 0,
    this.swapTotal = 0,
    this.load = 0,
    this.temp = 0,
    this.disk = 0,
    this.diskTotal = 0,
    this.netIn = 0,
    this.netOut = 0,
    this.netTotalUp = 0,
    this.netTotalDown = 0,
    this.trafficUp = 0,
    this.trafficDown = 0,
    this.process = 0,
    this.connections = 0,
    this.connectionsUdp = 0,
  });

  final String client;
  final DateTime time;
  final double cpu;
  final double gpu;
  final int ram;
  final int ramTotal;
  final int swap;
  final int swapTotal;
  final double load;
  final double temp;
  final int disk;
  final int diskTotal;
  final int netIn;
  final int netOut;
  final int netTotalUp;
  final int netTotalDown;
  final int trafficUp;
  final int trafficDown;
  final int process;
  final int connections;
  final int connectionsUdp;

  int get connectionsTcp =>
      (connections - connectionsUdp).clamp(0, connections);

  factory LoadRecord.fromJson(Map<String, dynamic> json, {String? clientId}) {
    // Support both flat `Record` and nested `v2.Report` records (older Komari `/api/recent/:uuid`).
    if (json['cpu'] is Map) {
      final s = NodeStatus.fromWsReport(
        clientId ?? '',
        json,
        online: true,
      );
      return LoadRecord(
        client: s.uuid,
        time: s.time ?? DateTime.now().toUtc(),
        cpu: s.cpu,
        gpu: s.gpu,
        ram: s.ram,
        ramTotal: s.ramTotal,
        swap: s.swap,
        swapTotal: s.swapTotal,
        load: s.load1,
        disk: s.disk,
        diskTotal: s.diskTotal,
        netIn: s.netIn,
        netOut: s.netOut,
        netTotalUp: s.netTotalUp,
        netTotalDown: s.netTotalDown,
        process: s.process,
        connections: s.connections,
        connectionsUdp: s.connectionsUdp,
      );
    }

    return LoadRecord(
      client: (json['client'] ?? clientId ?? '').toString(),
      time: KomariFormatters.parseDate(json['time']) ?? DateTime.now().toUtc(),
      cpu: KomariFormatters.toDouble(json['cpu']),
      gpu: KomariFormatters.toDouble(json['gpu']),
      ram: KomariFormatters.toInt(json['ram']),
      ramTotal: KomariFormatters.toInt(json['ram_total']),
      swap: KomariFormatters.toInt(json['swap']),
      swapTotal: KomariFormatters.toInt(json['swap_total']),
      load: KomariFormatters.toDouble(json['load']),
      temp: KomariFormatters.toDouble(json['temp']),
      disk: KomariFormatters.toInt(json['disk']),
      diskTotal: KomariFormatters.toInt(json['disk_total']),
      netIn: KomariFormatters.toInt(json['net_in']),
      netOut: KomariFormatters.toInt(json['net_out']),
      netTotalUp: KomariFormatters.toInt(json['net_total_up']),
      netTotalDown: KomariFormatters.toInt(json['net_total_down']),
      trafficUp: KomariFormatters.toInt(json['traffic_up']),
      trafficDown: KomariFormatters.toInt(json['traffic_down']),
      process: KomariFormatters.toInt(json['process']),
      connections: KomariFormatters.toInt(json['connections']),
      connectionsUdp: KomariFormatters.toInt(json['connections_udp']),
    );
  }
}

class PingRecord {
  const PingRecord({
    required this.taskId,
    required this.time,
    required this.value,
    this.client = '',
  });

  final int taskId;
  final DateTime time;

  /// Latency in ms; `< 0` indicates packet loss.
  final int value;
  final String client;

  factory PingRecord.fromJson(Map<String, dynamic> json) => PingRecord(
    taskId: KomariFormatters.toInt(json['task_id']),
    time: KomariFormatters.parseDate(json['time']) ?? DateTime.now().toUtc(),
    value: KomariFormatters.toInt(json['value'], -1),
    client: (json['client'] ?? '').toString(),
  );
}

class PingTaskSummary {
  const PingTaskSummary({
    required this.id,
    required this.name,
    this.type = 'icmp',
    this.interval = 60,
    this.defaultOn = false,
    this.loss = 0,
    this.min = 0,
    this.max = 0,
    this.avg = 0,
    this.latest = -1,
    this.total = 0,
    this.p50 = 0,
    this.p99 = 0,
    this.p99P50Ratio = 0,
  });

  final int id;
  final String name;
  final String type;
  final int interval;
  final bool defaultOn;
  final double loss;
  final int min;
  final int max;
  final int avg;
  final int latest;
  final int total;
  final int p50;
  final int p99;
  final double p99P50Ratio;

  factory PingTaskSummary.fromJson(Map<String, dynamic> json) =>
      PingTaskSummary(
        id: KomariFormatters.toInt(json['id']),
        name: (json['name'] ?? '').toString(),
        type: (json['type'] ?? 'icmp').toString(),
        interval: KomariFormatters.toInt(json['interval'], 60),
        defaultOn: json['default_on'] == true,
        loss: KomariFormatters.toDouble(json['loss']),
        min: KomariFormatters.toInt(json['min']),
        max: KomariFormatters.toInt(json['max']),
        avg: KomariFormatters.toInt(json['avg']),
        latest: KomariFormatters.toInt(json['latest'], -1),
        total: KomariFormatters.toInt(json['total']),
        p50: KomariFormatters.toInt(json['p50']),
        p99: KomariFormatters.toInt(json['p99']),
        p99P50Ratio: KomariFormatters.toDouble(json['p99_p50_ratio']),
      );
}

class PingRecordsResponse {
  const PingRecordsResponse({
    required this.records,
    required this.tasks,
    this.from,
    this.to,
  });

  final List<PingRecord> records;
  final List<PingTaskSummary> tasks;
  final DateTime? from;
  final DateTime? to;
}

/// Today's traffic delta & peak speeds derived from since-midnight load records.
class NodeDailyTraffic {
  const NodeDailyTraffic({
    required this.upBytes,
    required this.downBytes,
    required this.peakUpSpeed,
    required this.peakDownSpeed,
    this.peakUpAt,
    this.peakDownAt,
  });

  static const empty = NodeDailyTraffic(
    upBytes: 0,
    downBytes: 0,
    peakUpSpeed: 0,
    peakDownSpeed: 0,
  );

  final int upBytes;
  final int downBytes;
  final int peakUpSpeed;
  final int peakDownSpeed;
  final DateTime? peakUpAt;
  final DateTime? peakDownAt;

  int get totalBytes => upBytes + downBytes;

  factory NodeDailyTraffic.fromRecords(List<LoadRecord> records) {
    if (records.isEmpty) return empty;
    final sorted = List<LoadRecord>.from(records)
      ..sort((a, b) => a.time.compareTo(b.time));

    int peakUp = 0;
    int peakDown = 0;
    DateTime? peakUpAt;
    DateTime? peakDownAt;

    int deltaUp = 0;
    int deltaDown = 0;
    int? prevTotalUp;
    int? prevTotalDown;
    bool hasCounters = false;

    for (final r in sorted) {
      if (r.netOut > peakUp) {
        peakUp = r.netOut;
        peakUpAt = r.time;
      }
      if (r.netIn > peakDown) {
        peakDown = r.netIn;
        peakDownAt = r.time;
      }
      if (r.netTotalUp > 0 || r.netTotalDown > 0) {
        hasCounters = true;
        if (prevTotalUp != null && r.netTotalUp >= prevTotalUp) {
          deltaUp += r.netTotalUp - prevTotalUp;
        }
        if (prevTotalDown != null && r.netTotalDown >= prevTotalDown) {
          deltaDown += r.netTotalDown - prevTotalDown;
        }
        prevTotalUp = r.netTotalUp;
        prevTotalDown = r.netTotalDown;
      }
    }

    // Fallback: integrate speed if cumulative counters were unavailable/flat.
    if (!hasCounters || (deltaUp == 0 && deltaDown == 0 && sorted.length > 1)) {
      double estUp = 0;
      double estDown = 0;
      for (var i = 1; i < sorted.length; i++) {
        final dt = sorted[i].time.difference(sorted[i - 1].time).inSeconds;
        if (dt > 0 && dt <= 1800) {
          estUp += ((sorted[i].netOut + sorted[i - 1].netOut) / 2.0) * dt;
          estDown += ((sorted[i].netIn + sorted[i - 1].netIn) / 2.0) * dt;
        }
      }
      deltaUp = estUp.round();
      deltaDown = estDown.round();
    }

    return NodeDailyTraffic(
      upBytes: deltaUp,
      downBytes: deltaDown,
      peakUpSpeed: peakUp,
      peakDownSpeed: peakDown,
      peakUpAt: peakUpAt,
      peakDownAt: peakDownAt,
    );
  }
}

/// Combined view entity pairing a node's static info with latest status.
class NodeBundle {
  const NodeBundle({required this.info, this.status});

  final NodeInfo info;
  final NodeStatus? status;

  bool get isOnline => status?.online == true;
  double get cpu => status?.cpu ?? 0;
  double get ramPct => status?.ramPercent(info.memTotal) ?? 0;
  double get diskPct => status?.diskPercent(info.diskTotal) ?? 0;
  int get usedTraffic => KomariFormatters.computeUsedTraffic(
    status?.netTotalUp ?? 0,
    status?.netTotalDown ?? 0,
    info.trafficLimitType,
  );

  double get trafficPct {
    if (info.trafficLimit <= 0) return 0;
    return (usedTraffic / info.trafficLimit * 100).clamp(0, 100);
  }

  int? get expiryDays => KomariFormatters.daysUntilExpiry(info.expiredAt);
}

// ---------------------------------------------------------------------------
// Phase 2: Admin models
// ---------------------------------------------------------------------------

class AdminPingTask {
  const AdminPingTask({
    required this.id,
    this.weight = 0,
    required this.name,
    this.clients = const [],
    this.defaultOn = false,
    this.type = 'icmp',
    required this.target,
    this.interval = 60,
  });

  final int id;
  final int weight;
  final String name;
  final List<String> clients;
  final bool defaultOn;
  final String type;
  final String target;
  final int interval;

  factory AdminPingTask.fromJson(Map<String, dynamic> json) => AdminPingTask(
    id: KomariFormatters.toInt(json['id']),
    weight: KomariFormatters.toInt(json['weight']),
    name: (json['name'] ?? '').toString(),
    clients: (json['clients'] is List)
        ? (json['clients'] as List).map((e) => e.toString()).toList()
        : const [],
    defaultOn: json['default_on'] == true,
    type: (json['type'] ?? 'icmp').toString(),
    target: (json['target'] ?? '').toString(),
    interval: KomariFormatters.toInt(json['interval'], 60),
  );

  Map<String, dynamic> toJson() => {
    if (id > 0) 'id': id,
    'weight': weight,
    'name': name,
    'clients': clients,
    'default_on': defaultOn,
    'type': type,
    'target': target,
    'interval': interval,
  };
}

class AdminClientTraffic {
  const AdminClientTraffic({
    required this.uuid,
    this.mode = 'agent',
    this.resetDay = 1,
    this.intervalDays = 30,
    this.anchorDate = '',
    this.timezone = 'UTC',
    this.cycleStartAt,
    this.cycleEndAt,
    this.effectiveUp = 0,
    this.effectiveDown = 0,
    this.rawLastUp = 0,
    this.rawLastDown = 0,
    this.offsetUp = 0,
    this.offsetDown = 0,
    this.hasBaseline = false,
    this.calibratedAt,
    this.trafficLimit = 0,
    this.trafficLimitType = 'max',
  });

  final String uuid;
  final String mode;
  final int resetDay;
  final int intervalDays;
  final String anchorDate;
  final String timezone;
  final DateTime? cycleStartAt;
  final DateTime? cycleEndAt;
  final int effectiveUp;
  final int effectiveDown;
  final int rawLastUp;
  final int rawLastDown;
  final int offsetUp;
  final int offsetDown;
  final bool hasBaseline;
  final DateTime? calibratedAt;
  final int trafficLimit;
  final String trafficLimitType;

  factory AdminClientTraffic.fromJson(Map<String, dynamic> json) =>
      AdminClientTraffic(
        uuid: (json['uuid'] ?? '').toString(),
        mode: (json['mode'] ?? 'agent').toString(),
        resetDay: KomariFormatters.toInt(json['reset_day'], 1),
        intervalDays: KomariFormatters.toInt(json['interval_days'], 30),
        anchorDate: (json['anchor_date'] ?? '').toString(),
        timezone: (json['timezone'] ?? 'UTC').toString(),
        cycleStartAt: KomariFormatters.parseDate(json['cycle_start_at']),
        cycleEndAt: KomariFormatters.parseDate(json['cycle_end_at']),
        effectiveUp: KomariFormatters.toInt(json['effective_up']),
        effectiveDown: KomariFormatters.toInt(json['effective_down']),
        rawLastUp: KomariFormatters.toInt(json['raw_last_up']),
        rawLastDown: KomariFormatters.toInt(json['raw_last_down']),
        offsetUp: KomariFormatters.toInt(json['offset_up']),
        offsetDown: KomariFormatters.toInt(json['offset_down']),
        hasBaseline: json['has_baseline'] == true,
        calibratedAt: KomariFormatters.parseDate(json['calibrated_at']),
        trafficLimit: KomariFormatters.toInt(json['traffic_limit']),
        trafficLimitType: (json['traffic_limit_type'] ?? 'max').toString(),
      );
}

class ExecTaskResult {
  const ExecTaskResult({
    required this.client,
    required this.result,
    this.exitCode,
    this.finishedAt,
    this.createdAt,
  });

  final String client;
  final String result;
  final int? exitCode;
  final DateTime? finishedAt;
  final DateTime? createdAt;

  factory ExecTaskResult.fromJson(Map<String, dynamic> json) => ExecTaskResult(
    client: (json['client'] ?? '').toString(),
    result: (json['result'] ?? '').toString(),
    exitCode: json['exit_code'] == null
        ? null
        : KomariFormatters.toInt(json['exit_code']),
    finishedAt: KomariFormatters.parseDate(json['finished_at']),
    createdAt: KomariFormatters.parseDate(json['created_at']),
  );
}

class ExecTask {
  const ExecTask({
    required this.taskId,
    required this.clients,
    required this.command,
    this.results = const [],
  });

  final String taskId;
  final List<String> clients;
  final String command;
  final List<ExecTaskResult> results;

  factory ExecTask.fromJson(Map<String, dynamic> json) => ExecTask(
    taskId: (json['task_id'] ?? '').toString(),
    clients: json['clients'] is List
        ? (json['clients'] as List).map((e) => e.toString()).toList()
        : const [],
    command: (json['command'] ?? '').toString(),
    results: json['results'] is List
        ? (json['results'] as List)
            .whereType<Map>()
            .map((e) => ExecTaskResult.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const [],
  );
}

class OfflineNotificationRule {
  const OfflineNotificationRule({
    required this.client,
    required this.enable,
    this.gracePeriod = 180,
    this.lastNotified,
  });

  final String client;
  final bool enable;
  final int gracePeriod;
  final DateTime? lastNotified;

  factory OfflineNotificationRule.fromJson(Map<String, dynamic> json) =>
      OfflineNotificationRule(
        client: (json['client'] ?? '').toString(),
        enable: json['enable'] == true,
        gracePeriod: KomariFormatters.toInt(json['grace_period'], 180),
        lastNotified: KomariFormatters.parseDate(json['last_notified']),
      );

  Map<String, dynamic> toJson() => {
    'client': client,
    'enable': enable,
    'grace_period': gracePeriod,
  };
}

class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    this.ip = '',
    this.uuid = '',
    required this.message,
    required this.msgType,
    this.time,
  });

  final int id;
  final String ip;
  final String uuid;
  final String message;
  final String msgType;
  final DateTime? time;

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) => AuditLogEntry(
    id: KomariFormatters.toInt(json['id']),
    ip: (json['ip'] ?? '').toString(),
    uuid: (json['uuid'] ?? '').toString(),
    message: (json['message'] ?? '').toString(),
    msgType: (json['msg_type'] ?? 'info').toString(),
    time: KomariFormatters.parseDate(json['time']),
  );
}

class AdminSession {
  const AdminSession({
    required this.uuid,
    required this.session,
    this.userAgent = '',
    this.ip = '',
    this.loginMethod = '',
    this.latestOnline,
    this.latestIp = '',
    this.expires,
    this.createdAt,
  });

  final String uuid;
  final String session;
  final String userAgent;
  final String ip;
  final String loginMethod;
  final DateTime? latestOnline;
  final String latestIp;
  final DateTime? expires;
  final DateTime? createdAt;

  String get maskedToken {
    if (session.length <= 10) return session;
    return '${session.substring(0, 6)}…${session.substring(session.length - 4)}';
  }

  factory AdminSession.fromJson(Map<String, dynamic> json) => AdminSession(
    uuid: (json['uuid'] ?? '').toString(),
    session: (json['session'] ?? '').toString(),
    userAgent: (json['user_agent'] ?? '').toString(),
    ip: (json['ip'] ?? '').toString(),
    loginMethod: (json['login_method'] ?? '').toString(),
    latestOnline: KomariFormatters.parseDate(json['latest_online']),
    latestIp: (json['latest_ip'] ?? '').toString(),
    expires: KomariFormatters.parseDate(json['expires']),
    createdAt: KomariFormatters.parseDate(json['created_at']),
  );
}
