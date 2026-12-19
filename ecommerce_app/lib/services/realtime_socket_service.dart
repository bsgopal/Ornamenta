import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'backend_session_service.dart';
import 'api_constants.dart';

enum RealtimeConnectionStatus { disconnected, connecting, connected }

class RealtimeSocketService extends ChangeNotifier {
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _reconnectTimer;
  String? _token;
  ValueChanged<Map<String, dynamic>>? _onEvent;
  bool _isOwner = false;
  bool _disposed = false;
  int _reconnectAttempt = 0;
  int _generation = 0;
  RealtimeConnectionStatus _status = RealtimeConnectionStatus.disconnected;
  String? _lastError;
  final StreamController<Map<String, dynamic>> _eventController =
      StreamController<Map<String, dynamic>>.broadcast();

  /// Every realtime frame, for screens that want to react without owning the
  /// socket. `connect()` keeps a single callback, so a screen that called it
  /// overwrote the app-wide handler, and its `disconnect()` on dispose killed
  /// realtime for the whole app.
  Stream<Map<String, dynamic>> get events => _eventController.stream;

  RealtimeConnectionStatus get status => _status;
  bool get isConnected => _status == RealtimeConnectionStatus.connected;
  bool get isConnecting => _status == RealtimeConnectionStatus.connecting;
  String? get lastError => _lastError;

  void _setStatus(RealtimeConnectionStatus next, {String? error}) {
    if (_disposed) return;
    if (_status == next && _lastError == error) return;
    _status = next;
    _lastError = error;
    notifyListeners();
  }

  void connect({
    required String token,
    required bool isOwner,
    required ValueChanged<Map<String, dynamic>> onEvent,
  }) {
    if (_disposed || token.isEmpty) return;
    _token = token;
    _isOwner = isOwner;
    _onEvent = onEvent;
    _generation += 1;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _channel?.sink.close();
    _setStatus(RealtimeConnectionStatus.connecting);
    _open(_generation);
  }

  void disconnect() {
    _generation += 1;
    _token = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _channel?.sink.close();
    _channel = null;
    _setStatus(RealtimeConnectionStatus.disconnected);
  }

  @override
  void dispose() {
    _disposed = true;
    disconnect();
    _eventController.close();
    super.dispose();
  }

  Future<void> _open(int generation) async {
    final storedToken = _token;
    if (_disposed || storedToken == null || storedToken.isEmpty) return;
    _setStatus(RealtimeConnectionStatus.connecting);
    final token = await BackendSessionService.ensureFreshToken() ?? storedToken;
    if (_disposed || generation != _generation || _token == null) return;
    _token = token;

    final apiUri = Uri.parse(ApiConstants.baseUrl);
    final uri = apiUri.replace(
      scheme: apiUri.scheme == 'https' ? 'wss' : 'ws',
      path: '/api/v1/realtime',
      queryParameters: {'access_token': token},
    );

    final channel = WebSocketChannel.connect(uri);
    _channel = channel;
    try {
      await channel.ready;
      if (_disposed || !identical(channel, _channel)) {
        await channel.sink.close();
        return;
      }
      _reconnectAttempt = 0;
      _subscription = channel.stream.listen(
        _handleMessage,
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Realtime WebSocket stream error.');
          _scheduleReconnect(channel, error: error.runtimeType.toString());
        },
        onDone: () {
          if (kDebugMode) {
            debugPrint('Realtime WebSocket closed; reconnecting.');
          }
          _scheduleReconnect(channel);
        },
        cancelOnError: true,
      );
      _setStatus(RealtimeConnectionStatus.connected);
      if (kDebugMode) {
        debugPrint(
          'Realtime WebSocket connected: '
          '${uri.replace(queryParameters: const {})}',
        );
      }
    } catch (error) {
      debugPrint(
        'Realtime WebSocket connection failed (${error.runtimeType}).',
      );
      _scheduleReconnect(channel, error: error.runtimeType.toString());
    }
  }

  void _handleMessage(dynamic message) {
    if (message is! String) return;
    try {
      final decoded = jsonDecode(message);
      if (decoded is! Map) return;
      final event = Map<String, dynamic>.from(decoded);
      final eventType = event['type'];
      if (eventType is! String || eventType.isEmpty) return;
      if (kDebugMode) {
        debugPrint('Realtime WebSocket event received: $eventType');
      }
      final enriched = <String, dynamic>{...event, 'isOwner': _isOwner};
      if (!_eventController.isClosed) _eventController.add(enriched);
      _onEvent?.call(enriched);
    } on FormatException catch (error) {
      debugPrint('Ignoring malformed realtime WebSocket message: $error');
    }
  }

  void _scheduleReconnect(WebSocketChannel channel, {String? error}) {
    if (_disposed || !identical(channel, _channel) || _token == null) return;
    _subscription?.cancel();
    _subscription = null;
    _channel = null;
    unawaited(channel.sink.close());
    _setStatus(RealtimeConnectionStatus.connecting, error: error);
    _reconnectTimer?.cancel();
    final exponent = _reconnectAttempt.clamp(0, 5).toInt();
    final seconds = 1 << exponent;
    _reconnectAttempt += 1;
    final generation = _generation;
    _reconnectTimer = Timer(
      Duration(seconds: seconds),
      () => _open(generation),
    );
  }
}
