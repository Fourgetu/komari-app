/// Supported authentication modes against a Komari Monitor server.
enum AuthMode {
  guest,
  password,
  apiKey;

  String get label => switch (this) {
    AuthMode.guest => '访客免登',
    AuthMode.password => '管理员账密',
    AuthMode.apiKey => 'API Key',
  };

  static AuthMode fromString(String? raw) => switch (raw) {
    'password' => AuthMode.password,
    'apiKey' || 'api_key' => AuthMode.apiKey,
    _ => AuthMode.guest,
  };
}

/// Real-time telemetry transport preference.
enum TransportMode {
  auto,
  rpc2Polling,
  webSocket;

  String get label => switch (this) {
    TransportMode.auto => '自动（RPC2 优先 / 自动兼容）',
    TransportMode.rpc2Polling => 'JSON-RPC 2.0 轮询',
    TransportMode.webSocket => 'WebSocket（需 API Key 或服务端允许）',
  };

  static TransportMode fromString(String? raw) => switch (raw) {
    'rpc2Polling' => TransportMode.rpc2Polling,
    'webSocket' => TransportMode.webSocket,
    _ => TransportMode.auto,
  };
}

/// Non-sensitive metadata for a saved Komari server instance.
///
/// Secrets (`apiKey`, `sessionToken`) are NEVER persisted inside this class;
/// they live exclusively in `SecureVault` (`flutter_secure_storage`).
class ServerProfile {
  const ServerProfile({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.authMode = AuthMode.guest,
    this.username,
    this.transportMode = TransportMode.auto,
    this.lastServerVersion,
    this.siteTitle,
    this.isPrivateSite = false,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String baseUrl;
  final AuthMode authMode;
  final String? username;
  final TransportMode transportMode;
  final String? lastServerVersion;
  final String? siteTitle;
  final bool isPrivateSite;
  final DateTime createdAt;

  String get displayTitle =>
      (siteTitle != null && siteTitle!.trim().isNotEmpty)
          ? siteTitle!.trim()
          : name;

  String get hostLabel {
    final uri = Uri.tryParse(baseUrl);
    return uri?.host.isNotEmpty == true ? uri!.host : baseUrl;
  }

  ServerProfile copyWith({
    String? id,
    String? name,
    String? baseUrl,
    AuthMode? authMode,
    String? username,
    bool clearUsername = false,
    TransportMode? transportMode,
    String? lastServerVersion,
    String? siteTitle,
    bool? isPrivateSite,
    DateTime? createdAt,
  }) {
    return ServerProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      authMode: authMode ?? this.authMode,
      username: clearUsername ? null : (username ?? this.username),
      transportMode: transportMode ?? this.transportMode,
      lastServerVersion: lastServerVersion ?? this.lastServerVersion,
      siteTitle: siteTitle ?? this.siteTitle,
      isPrivateSite: isPrivateSite ?? this.isPrivateSite,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'baseUrl': baseUrl,
    'authMode': authMode.name,
    if (username != null) 'username': username,
    'transportMode': transportMode.name,
    if (lastServerVersion != null) 'lastServerVersion': lastServerVersion,
    if (siteTitle != null) 'siteTitle': siteTitle,
    'isPrivateSite': isPrivateSite,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };

  factory ServerProfile.fromJson(Map<String, dynamic> json) => ServerProfile(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? 'Komari',
    baseUrl: json['baseUrl']?.toString() ?? '',
    authMode: AuthMode.fromString(json['authMode']?.toString()),
    username: json['username']?.toString(),
    transportMode: TransportMode.fromString(json['transportMode']?.toString()),
    lastServerVersion: json['lastServerVersion']?.toString(),
    siteTitle: json['siteTitle']?.toString(),
    isPrivateSite: json['isPrivateSite'] == true,
    createdAt:
        DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
        DateTime.now().toUtc(),
  );
}

/// Example placeholder URL displayed inside input hints.
const kExampleSiteUrl = 'https://monitor.example.com';
