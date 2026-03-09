import 'dart:async';
import 'dart:developer' as developer;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

enum ConnectionStatus { disconnected, connecting, connected }

class WebSocketMessage {
  final String text;
  final bool isError;
  final DateTime timestamp;

  WebSocketMessage(this.text, {this.isError = false}) : timestamp = DateTime.now();
}

class WebSocketService extends ChangeNotifier {
  static final WebSocketService _instance = WebSocketService._internal();

  factory WebSocketService() {
    return _instance;
  }

  WebSocketService._internal() {
    _initConnectivityListener();
  }

  WebSocketChannel? _channel;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  final List<WebSocketMessage> _messages = [];

  String _currentBaseUrl = '';
  List<MapEntry<String, String>> _currentParams = [];

  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  final int _maxReconnectAttempts = 5;

  late StreamSubscription<List<ConnectivityResult>> _connectivitySubscription;
  bool _isIntentionalDisconnect = false;

  ConnectionStatus get status => _status;
  List<WebSocketMessage> get messages => List.unmodifiable(_messages);

  void _initConnectivityListener() {
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (results.contains(ConnectivityResult.none)) {
        _log('🚫 Network lost.');
        if (_status == ConnectionStatus.connected) {
          _handleDisconnect('Network lost');
        }
      } else {
        _log('📶 Network available: ${results.join(", ")}');
        if (_status == ConnectionStatus.disconnected && !_isIntentionalDisconnect && _currentBaseUrl.isNotEmpty) {
          _log('🔄 Network restored, attempting reconnect...');
          _attemptReconnect();
        }
      }
    });
  }

  @override
  void dispose() {
    _connectivitySubscription.cancel();
    _channel?.sink.close();
    _stopHeartbeat();
    _reconnectTimer?.cancel();
    super.dispose();
  }

  void _log(String message, {bool isError = false}) {
    developer.log(message, name: 'WebSocketService', level: isError ? 1000 : 800);
    _messages.add(WebSocketMessage(message, isError: isError));
    notifyListeners();
  }

  void clearMessages() {
    _messages.clear();
    notifyListeners();
  }

  String buildUrl(String baseUrl, List<MapEntry<String, String>> params) {
    if (params.isEmpty) return baseUrl;

    try {
      final uri = Uri.parse(baseUrl);
      final queryParams = Map<String, String>.from(uri.queryParameters);

      for (final param in params) {
        if (param.key.trim().isNotEmpty) {
          queryParams[param.key.trim()] = param.value.trim();
        }
      }

      return uri.replace(queryParameters: queryParams).toString();
    } catch (e) {
      _log('❌ Error building URL: $e', isError: true);
      return baseUrl;
    }
  }

  void connect(String baseUrl, List<MapEntry<String, String>> params) {
    _isIntentionalDisconnect = false;
    _currentBaseUrl = baseUrl;
    _currentParams = params;
    _reconnectAttempts = 0;
    _connectInternal();
  }

  void _connectInternal() {
    if (_status == ConnectionStatus.connecting || _status == ConnectionStatus.connected) {
      return;
    }

    if (_currentBaseUrl.isEmpty) {
      _log('❌ WebSocket URL cannot be empty', isError: true);
      return;
    }

    final finalUrl = buildUrl(_currentBaseUrl, _currentParams);

    _status = ConnectionStatus.connecting;
    notifyListeners();
    _log('⏳ Connecting to $finalUrl...');

    try {
      final uri = Uri.parse(finalUrl);
      if (uri.scheme != 'ws' && uri.scheme != 'wss') {
        throw FormatException('URL must use ws or wss scheme');
      }

      _channel = WebSocketChannel.connect(uri);

      _channel!.ready.then((_) {
        _status = ConnectionStatus.connected;
        _reconnectAttempts = 0;
        notifyListeners();
        _log('✅ Connected to $finalUrl');
        _startHeartbeat();
      }).catchError((e) {
        _log('❌ Connection failed: $e', isError: true);
        _handleDisconnect('Connection failed');
        _attemptReconnect();
      });

      _channel!.stream.listen(
        (message) {
          _log('📥 Received: $message');
        },
        onDone: () {
          final closeCode = _channel?.closeCode;
          final closeReason = _channel?.closeReason;
          _log('🔌 Connection closed. Code: $closeCode, Reason: $closeReason');

          _handleDisconnect('Connection closed by server');

          if (!_isIntentionalDisconnect) {
            if (closeCode == 1001 || closeCode == 1006 || closeCode == null) {
               _log('🔄 Unexpected closure (Code $closeCode). Attempting reconnect...');
               _attemptReconnect();
            }
          }
        },
        onError: (error) {
          _log('❌ WebSocket error: $error', isError: true);
          _handleDisconnect('WebSocket error');
          if (!_isIntentionalDisconnect) {
             _attemptReconnect();
          }
        },
      );
    } catch (e) {
      _log('❌ Failed to initiate connection: $e', isError: true);
      _handleDisconnect('Failed to initiate connection');
    }
  }

  void _attemptReconnect() {
    if (_isIntentionalDisconnect || _currentBaseUrl.isEmpty) return;

    if (_reconnectAttempts >= _maxReconnectAttempts) {
      _log('🚫 Max reconnect attempts reached. Please connect manually.', isError: true);
      return;
    }

    _reconnectAttempts++;
    // Exponential backoff: 2s, 4s, 8s, 16s, 32s...
    final delaySeconds = 1 << _reconnectAttempts; // 2^attempts
    _log('⏳ Attempting reconnect $_reconnectAttempts/$_maxReconnectAttempts in $delaySeconds seconds...');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      if (!_isIntentionalDisconnect && _status == ConnectionStatus.disconnected) {
        _connectInternal();
      }
    });
  }

  void disconnect() {
    if (_status == ConnectionStatus.disconnected) return;

    _isIntentionalDisconnect = true;
    _log('🛑 Disconnecting manually...');
    _reconnectTimer?.cancel();
    _channel?.sink.close();
    _handleDisconnect('Disconnected manually');
  }

  void _handleDisconnect(String reason) {
    _stopHeartbeat();
    if (_status != ConnectionStatus.disconnected) {
      _status = ConnectionStatus.disconnected;
      _channel = null;
      notifyListeners();
    }
  }

  void _startHeartbeat() {
    _stopHeartbeat();
    // 3 minutes heartbeat
    _heartbeatTimer = Timer.periodic(const Duration(minutes: 3), (timer) {
      if (_status == ConnectionStatus.connected) {
        try {
          _log('💓 Sending heartbeat (ping)...');
          _channel?.sink.add('{"action": "ping"}'); // A common JSON payload, or just "ping"
        } catch (e) {
          _log('❌ Failed to send heartbeat: $e', isError: true);
        }
      }
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  // Method to refresh connection on app resume
  void refreshConnection() {
      if (!_isIntentionalDisconnect && _currentBaseUrl.isNotEmpty && _status == ConnectionStatus.disconnected) {
          _log('🔄 App resumed. Refreshing connection...');
          _reconnectAttempts = 0;
          _connectInternal();
      }
  }
}
