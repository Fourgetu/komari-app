import 'dart:async';
import 'dart:convert';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../data/models/komari_models.dart';
import '../../data/models/server_profile.dart';
import 'komari_client.dart';

enum ActiveTransport {
  idle,
  rpc2Polling,
  rpc2WebSocket,
  reconnecting,
}

/// Manages lifecycle-aware live status streaming for the active Komari server.
///
/// Uses `POST /api/rpc2` (`common:getNodesLatestStatus`) by default so cached
/// 1-hour Ping stats, traffic ledger metadata, and reverse-proxy/CDN
/// deployments all work reliably. When configured for WebSocket (with API Key
/// auth or servers allowing direct WS), connects to `GET /api/rpc2` WS and
/// falls back seamlessly to HTTP POST polling on failure.
class RealtimeStreamController {
  RealtimeStreamController({
    required this.client,
    required this.onData,
    required this.onError,
    required this.onTransportChanged,
    this.interval = const Duration(seconds: 3),
  });

  final KomariClient client;
  final void Function(Map<String, NodeStatus> statuses) onData;
  final void Function(Object error) onError;
  final void Function(ActiveTransport transport) onTransportChanged;
  Duration interval;

  Timer? _timer;
  WebSocketChannel? _wsChannel;
  StreamSubscription<dynamic>? _wsSub;
  bool _running = false;
  bool _paused = false;
  bool _inFlight = false;
  int _consecutiveErrors = 0;
  int _wsRpcId = 1000;

  void start() {
    if (_running) return;
    _running = true;
    _paused = false;
    _consecutiveErrors = 0;
    _beginTransport();
  }

  void updateInterval(Duration next) {
    if (interval == next) return;
    interval = next;
    if (_running && !_paused) {
      _restartPollingTimer();
    }
  }

  void pause() {
    _paused = true;
    _timer?.cancel();
    _timer = null;
    _closeWs();
    onTransportChanged(ActiveTransport.idle);
  }

  void resume() {
    if (!_running || !_paused) return;
    _paused = false;
    _consecutiveErrors = 0;
    _beginTransport();
  }

  void dispose() {
    _running = false;
    _timer?.cancel();
    _timer = null;
    _closeWs();
  }

  void _beginTransport() {
    final mode = client.profile.transportMode;
    final canTryWs =
        mode == TransportMode.webSocket &&
        client.profile.authMode == AuthMode.apiKey;
    if (canTryWs) {
      _startRpc2WebSocket();
    } else {
      _startRpc2Polling();
    }
  }

  Future<void> _startRpc2WebSocket() async {
    _closeWs();
    _timer?.cancel();
    try {
      final httpUri = Uri.parse('${client.baseUrl}/api/rpc2');
      final wsUri = httpUri.replace(
        scheme: httpUri.scheme == 'https' ? 'wss' : 'ws',
      );
      final headers = await client.buildAuthHeaders();
      final channel = IOWebSocketChannel.connect(
        wsUri,
        headers: headers,
        pingInterval: const Duration(seconds: 25),
      );
      await channel.ready.timeout(const Duration(seconds: 6));
      if (!_running || _paused) {
        await channel.sink.close();
        return;
      }
      _wsChannel = channel;
      onTransportChanged(ActiveTransport.rpc2WebSocket);

      _wsSub = channel.stream.listen(
        (raw) {
          try {
            final decoded = raw is String ? jsonDecode(raw) : raw;
            if (decoded is Map && decoded['result'] is Map) {
              final out = <String, NodeStatus>{};
              for (final e in (decoded['result'] as Map).entries) {
                if (e.value is Map) {
                  final id = e.key.toString();
                  out[id] = NodeStatus.fromRpcJson(
                    id,
                    Map<String, dynamic>.from(e.value as Map),
                  );
                }
              }
              _consecutiveErrors = 0;
              onData(out);
            }
          } catch (_) {
            // Ignore malformed individual frame
          }
        },
        onError: (_) => _fallbackToPolling(),
        onDone: () {
          if (_running && !_paused) _fallbackToPolling();
        },
        cancelOnError: true,
      );

      void sendGet() {
        if (_wsChannel == null || _paused || !_running) return;
        _wsChannel!.sink.add(
          jsonEncode({
            'jsonrpc': '2.0',
            'id': _wsRpcId++,
            'method': 'common:getNodesLatestStatus',
          }),
        );
      }

      sendGet();
      _timer = Timer.periodic(interval, (_) => sendGet());
    } catch (_) {
      _fallbackToPolling();
    }
  }

  void _fallbackToPolling() {
    _closeWs();
    if (_running && !_paused) {
      _startRpc2Polling();
    }
  }

  void _startRpc2Polling() {
    _closeWs();
    onTransportChanged(ActiveTransport.rpc2Polling);
    _pollOnce();
    _restartPollingTimer();
  }

  void _restartPollingTimer() {
    _timer?.cancel();
    final backoffFactor = _consecutiveErrors <= 0
        ? 1
        : (_consecutiveErrors == 1 ? 2 : (_consecutiveErrors == 2 ? 4 : 6));
    final effective = Duration(
      seconds: (interval.inSeconds * backoffFactor).clamp(2, 60),
    );
    _timer = Timer.periodic(effective, (_) => _pollOnce());
  }

  Future<void> _pollOnce() async {
    if (!_running || _paused || _inFlight) return;
    _inFlight = true;
    try {
      final statuses = await client.getNodesLatestStatus();
      if (!_running || _paused) return;
      final hadErrors = _consecutiveErrors > 0;
      _consecutiveErrors = 0;
      onTransportChanged(ActiveTransport.rpc2Polling);
      onData(statuses);
      if (hadErrors) _restartPollingTimer();
    } catch (e) {
      if (!_running || _paused) return;
      _consecutiveErrors++;
      onTransportChanged(ActiveTransport.reconnecting);
      onError(e);
      _restartPollingTimer();
    } finally {
      _inFlight = false;
    }
  }

  void _closeWs() {
    _wsSub?.cancel();
    _wsSub = null;
    try {
      _wsChannel?.sink.close();
    } catch (_) {}
    _wsChannel = null;
  }
}
