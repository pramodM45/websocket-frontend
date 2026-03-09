import 'package:flutter/material.dart';
import 'websocket_service.dart';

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
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00FF9D), // Emerald neon
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          filled: true,
        ),
      ),
      home: const WebSocketTesterPage(),
    );
  }
}

class WebSocketTesterPage extends StatefulWidget {
  const WebSocketTesterPage({super.key});

  @override
  State<WebSocketTesterPage> createState() => _WebSocketTesterPageState();
}

class _WebSocketTesterPageState extends State<WebSocketTesterPage> with WidgetsBindingObserver {
  final _urlController = TextEditingController(text: 'wss://echo.websocket.events');
  final ScrollController _scrollController = ScrollController();
  final WebSocketService _webSocketService = WebSocketService();

  // List to store Key-Value pairs for Query Parameters
  final List<MapEntry<TextEditingController, TextEditingController>> _queryParams = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Add default Key-Value pair
    _addQueryParamRow(key: 'userId', value: '123');
    _addQueryParamRow(key: 'token', value: 'abc');

    _webSocketService.addListener(_onServiceUpdate);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _webSocketService.removeListener(_onServiceUpdate);
    _urlController.dispose();
    _scrollController.dispose();
    for (var pair in _queryParams) {
      pair.key.dispose();
      pair.value.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _webSocketService.refreshConnection();
    }
  }

  void _onServiceUpdate() {
    setState(() {}); // Rebuild UI based on service state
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

  void _addQueryParamRow({String key = '', String value = ''}) {
    setState(() {
      _queryParams.add(MapEntry(
        TextEditingController(text: key),
        TextEditingController(text: value),
      ));
    });
  }

  void _removeQueryParamRow(int index) {
    setState(() {
      final pair = _queryParams.removeAt(index);
      pair.key.dispose();
      pair.value.dispose();
    });
  }

  void _connect() {
    final baseUrl = _urlController.text.trim();
    final params = _queryParams
        .where((pair) => pair.key.text.trim().isNotEmpty)
        .map((pair) => MapEntry(pair.key.text.trim(), pair.value.text.trim()))
        .toList();

    _webSocketService.connect(baseUrl, params);
  }

  void _disconnect() {
    _webSocketService.disconnect();
  }

  Color _getStatusColor() {
    switch (_webSocketService.status) {
      case ConnectionStatus.disconnected:
        return Colors.redAccent;
      case ConnectionStatus.connecting:
        return Colors.orangeAccent;
      case ConnectionStatus.connected:
        return Colors.greenAccent;
    }
  }

  String _getStatusText() {
    switch (_webSocketService.status) {
      case ConnectionStatus.disconnected:
        return 'Disconnected';
      case ConnectionStatus.connecting:
        return 'Connecting...';
      case ConnectionStatus.connected:
        return 'Connected';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebSocket Tester 📡'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_sweep),
            tooltip: 'Clear Console',
            onPressed: () => _webSocketService.clearMessages(),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Indicator
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                child: Row(
                  children: [
                    const Text(
                      'Status:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.circle,
                      color: _getStatusColor(),
                      size: 14,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _getStatusText(),
                      style: TextStyle(
                        fontSize: 16,
                        color: _getStatusColor(),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // URL Input
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                labelText: 'WebSocket URL',
                hintText: 'wss://example.com/dev',
                prefixIcon: Icon(Icons.link),
              ),
            ),
            const SizedBox(height: 16),

            // Query Parameters (Key-Value)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Query Parameters',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        TextButton.icon(
                          onPressed: _addQueryParamRow,
                          icon: const Icon(Icons.add),
                          label: const Text('Add Row'),
                        ),
                      ],
                    ),
                    const Divider(),
                    if (_queryParams.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0),
                        child: Text('No parameters added.', style: TextStyle(color: Colors.grey)),
                      ),
                    ..._queryParams.asMap().entries.map((entry) {
                      final index = entry.key;
                      final pair = entry.value;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: pair.key,
                                decoration: const InputDecoration(
                                  hintText: 'Key',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: pair.value,
                                decoration: const InputDecoration(
                                  hintText: 'Value',
                                  isDense: true,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                              onPressed: () => _removeQueryParamRow(index),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _webSocketService.status == ConnectionStatus.disconnected
                        ? _connect
                        : null,
                    icon: const Icon(Icons.power),
                    label: const Text('Connect', style: TextStyle(fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.green.shade800,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _webSocketService.status != ConnectionStatus.disconnected
                        ? _disconnect
                        : null,
                    icon: const Icon(Icons.power_off),
                    label: const Text('Disconnect', style: TextStyle(fontSize: 16)),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.red.shade800,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Message Console
            const Text(
              'Console Log 📝',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black12,
                  border: Border.all(color: Colors.white24),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(12),
                  itemCount: _webSocketService.messages.length,
                  itemBuilder: (context, index) {
                    final msg = _webSocketService.messages[index];
                    final timeStr = msg.timestamp.toIso8601String().split('T')[1].split('.')[0];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6.0),
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                          children: [
                            TextSpan(
                              text: '[$timeStr] ',
                              style: const TextStyle(color: Colors.grey),
                            ),
                            TextSpan(
                              text: msg.text,
                              style: TextStyle(
                                color: msg.isError ? Colors.redAccent : Colors.white70,
                                fontWeight: msg.isError ? FontWeight.bold : FontWeight.normal,
                              ),
                            ),
                          ],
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
