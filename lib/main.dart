import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WebSocket Tester',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const WebSocketTesterPage(),
    );
  }
}

enum ConnectionStatus { disconnected, connecting, connected }

class WebSocketTesterPage extends StatefulWidget {
  const WebSocketTesterPage({super.key});

  @override
  State<WebSocketTesterPage> createState() => _WebSocketTesterPageState();
}

class _WebSocketTesterPageState extends State<WebSocketTesterPage> {
  final _urlController = TextEditingController(
    text: 'wss://echo.websocket.events',
  );
  final _paramsController = TextEditingController(
    text: '{\n  "userId": "123",\n  "token": "abc"\n}',
  );

  WebSocketChannel? _channel;
  ConnectionStatus _status = ConnectionStatus.disconnected;
  final List<String> _messages = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _urlController.dispose();
    _paramsController.dispose();
    _channel?.sink.close();
    _scrollController.dispose();
    super.dispose();
  }

  void _addMessage(String message, {bool isError = false}) {
    final timestamp = DateTime.now().toLocal().toString().split('.')[0];
    final formattedMessage = '[$timestamp] ${isError ? "Error: " : ""}$message';

    setState(() {
      _messages.add(formattedMessage);
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _connect() {
    if (_status == ConnectionStatus.connected ||
        _status == ConnectionStatus.connecting) {
      return;
    }

    final baseUrl = _urlController.text.trim();
    if (baseUrl.isEmpty) {
      _addMessage('WebSocket URL cannot be empty', isError: true);
      return;
    }

    final paramsText = _paramsController.text.trim();
    String finalUrl = baseUrl;

    if (paramsText.isNotEmpty) {
      try {
        final Map<String, dynamic> params = jsonDecode(paramsText);
        if (params.isNotEmpty) {
          final uri = Uri.parse(baseUrl);

          // Merge existing query params with new ones from JSON
          final Map<String, String> queryParams = Map.from(uri.queryParameters);
          params.forEach((key, value) {
            queryParams[key] = value.toString();
          });

          finalUrl = uri.replace(queryParameters: queryParams).toString();
        }
      } catch (e) {
        _addMessage('Invalid JSON in Query Parameters: $e', isError: true);
        return;
      }
    }

    setState(() {
      _status = ConnectionStatus.connecting;
    });
    _addMessage('Connecting to $finalUrl...');

    try {
      final uri = Uri.parse(finalUrl);
      if (uri.scheme != 'ws' && uri.scheme != 'wss') {
        throw FormatException('URL must use ws or wss scheme');
      }

      _channel = WebSocketChannel.connect(uri);

      _channel!.ready.then((_) {
        setState(() {
          _status = ConnectionStatus.connected;
        });
        _addMessage('Connected to $finalUrl');
      }).catchError((e) {
        _handleDisconnect('Connection failed: $e');
      });

      _channel!.stream.listen(
        (message) {
          _addMessage(message.toString());
        },
        onDone: () {
          _handleDisconnect('Connection closed by server');
        },
        onError: (error) {
          _handleDisconnect('WebSocket error: $error');
        },
      );
    } catch (e) {
      _handleDisconnect('Failed to initiate connection: $e');
    }
  }

  void _disconnect() {
    if (_status == ConnectionStatus.disconnected) return;

    _addMessage('Disconnecting...');
    _channel?.sink.close();
    _handleDisconnect('Disconnected manually');
  }

  void _handleDisconnect(String reason) {
    if (_status != ConnectionStatus.disconnected) {
      setState(() {
        _status = ConnectionStatus.disconnected;
        _channel = null;
      });
      _addMessage(reason, isError: reason.contains('error') || reason.contains('failed'));
    }
  }

  Color _getStatusColor() {
    switch (_status) {
      case ConnectionStatus.disconnected:
        return Colors.red;
      case ConnectionStatus.connecting:
        return Colors.orange;
      case ConnectionStatus.connected:
        return Colors.green;
    }
  }

  String _getStatusText() {
    switch (_status) {
      case ConnectionStatus.disconnected:
        return 'Disconnected';
      case ConnectionStatus.connecting:
        return 'Connecting';
      case ConnectionStatus.connected:
        return 'Connected';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebSocket Tester'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Status: ',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                Icon(
                  Icons.circle,
                  color: _getStatusColor(),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Text(
                  _getStatusText(),
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'WebSocket URL',
                border: OutlineInputBorder(),
                hintText: 'wss://example.com/dev',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _paramsController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Query Parameters JSON',
                border: OutlineInputBorder(),
                hintText: '{\n  "userId": "123",\n  "token": "abc"\n}',
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                ElevatedButton(
                  onPressed: _status == ConnectionStatus.disconnected
                      ? _connect
                      : null,
                  child: const Text('Connect'),
                ),
                const SizedBox(width: 16),
                ElevatedButton(
                  onPressed: _status != ConnectionStatus.disconnected
                      ? _disconnect
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade100,
                  ),
                  child: const Text('Disconnect'),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _messages.clear();
                    });
                  },
                  child: const Text('Clear Console'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Messages',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(8),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final msg = _messages[index];
                    final isError = msg.contains('Error:') || msg.contains('failed') || msg.contains('error');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4.0),
                      child: Text(
                        msg,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          color: isError ? Colors.red : Colors.black87,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
