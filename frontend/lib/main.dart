import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const WhatsAppPocApp());
}

const String _apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8000/api',
);

const Color chocolateBrown = Color(0xFF4A2C1A);
const Color chocolateGold = Color(0xFFD7A441);
const Color chocolateCream = Color(0xFFFFF7E8);
const Color chocolateRed = Color(0xFF9E2F22);
const Color chocolateGreen = Color(0xFF14853D);
const Color chocolateAmber = Color(0xFFB8870B);

class WhatsAppPocApp extends StatelessWidget {
  const WhatsAppPocApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'WhatsApp Chatbot PoC',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: chocolateGold,
          primary: chocolateBrown,
          secondary: chocolateGold,
          surface: chocolateCream,
        ),
        scaffoldBackgroundColor: chocolateCream,
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: chocolateBrown,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
      home: const LandingScreen(),
    );
  }
}

class ApiClient {
  const ApiClient();

  Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse('$_apiBaseUrl$path').replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> _get(String path, [Map<String, String>? query]) async {
    final response = await http.get(_uri(path, query));
    return _decode(response);
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final response = await http.post(
      _uri(path),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return _decode(response);
  }

  Map<String, dynamic> _decode(http.Response response) {
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw Exception(data['error'] as String? ?? 'Backend returned ${response.statusCode}');
    }
    return data;
  }

  Future<Map<String, dynamic>> resolveCustomer({
    required String phoneNumber,
    required String whatsappName,
  }) {
    return _post('/customers/resolve/', {
      'phone_number': phoneNumber,
      'whatsapp_name': whatsappName,
    });
  }

  Future<Map<String, dynamic>> sendChatMessage({
    required String conversationId,
    required String message,
  }) {
    return _post('/chat/', {
      'conversation_id': conversationId,
      'message': message,
    });
  }

  Future<Map<String, dynamic>> customers(String query) {
    return _get('/customers/', query.isEmpty ? null : {'q': query});
  }

  Future<Map<String, dynamic>> conversations(String customerId) {
    return _get('/conversations/', {'customer_id': customerId});
  }

  Future<Map<String, dynamic>> conversationHistory(String conversationId) {
    return _get('/conversations/$conversationId/history/');
  }

  Future<Map<String, dynamic>> judgementSummary(List<String> customerIds) {
    return _get(
      '/judgements/summary/',
      customerIds.isEmpty ? null : {'customer_ids': customerIds.join(',')},
    );
  }

  Future<Map<String, dynamic>> judgementSummaryToday(List<String> customerIds) {
    final query = <String, String>{'period': 'today'};
    if (customerIds.isNotEmpty) {
      query['customer_ids'] = customerIds.join(',');
    }
    return _get('/judgements/summary/', query);
  }

  Future<Map<String, dynamic>> judgements({
    List<String> customerIds = const [],
    String classification = '',
  }) {
    final query = <String, String>{};
    if (customerIds.isNotEmpty) {
      query['customer_ids'] = customerIds.join(',');
    }
    if (classification.isNotEmpty) {
      query['classification'] = classification;
    }
    return _get('/judgements/', query.isEmpty ? null : query);
  }

  Future<Map<String, dynamic>> tokenUsageSummary(List<String> customerIds) {
    return _get(
      '/token-usage/summary/',
      customerIds.isEmpty ? null : {'customer_ids': customerIds.join(',')},
    );
  }

  Future<Map<String, dynamic>> tokenUsageTotals(List<String> customerIds, {String period = ''}) {
    final query = <String, String>{'totals': '1'};
    if (period.isNotEmpty) {
      query['period'] = period;
    }
    if (customerIds.isNotEmpty) {
      query['customer_ids'] = customerIds.join(',');
    }
    return _get('/token-usage/summary/', query);
  }

  Future<Map<String, dynamic>> tokenUsage(List<String> customerIds) {
    return _get(
      '/token-usage/',
      customerIds.isEmpty ? null : {'customer_ids': customerIds.join(',')},
    );
  }
}

String formatPhoneNumber(String phone) {
  final compact = phone.replaceAll(' ', '');
  if (compact.length <= 4) {
    return phone;
  }
  return '${compact.substring(0, 4)} ${compact.substring(4)}';
}

String formatTimestamp(Object? value) {
  if (value == null) {
    return '-';
  }
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) {
    return value.toString();
  }
  final hkTime = parsed.toUtc().add(const Duration(hours: 8));
  String two(int number) => number.toString().padLeft(2, '0');
  return '${hkTime.year}-${two(hkTime.month)}-${two(hkTime.day)} '
      '${two(hkTime.hour)}:${two(hkTime.minute)}:${two(hkTime.second)}';
}

String formatNumber(Object? value) {
  final raw = value?.toString() ?? '0';
  final number = int.tryParse(raw) ?? double.tryParse(raw)?.round() ?? 0;
  final text = number.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    final position = text.length - i;
    buffer.write(text[i]);
    if (position > 1 && position % 3 == 1) {
      buffer.write(',');
    }
  }
  return buffer.toString();
}

Color judgementColor(String classification) {
  switch (classification.toLowerCase()) {
    case 'positive':
      return chocolateGreen;
    case 'negative':
      return chocolateRed;
    case 'uncertain':
      return chocolateAmber;
    default:
      return chocolateBrown;
  }
}

Future<void> showCopyableErrorDialog(BuildContext context, Object error) {
  final message = error.toString().replaceFirst('Exception: ', '');
  return showDialog<void>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Error'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            child: SelectableText(message),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: message));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Error copied')),
              );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      );
    },
  );
}

class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  final ApiClient _api = const ApiClient();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  bool _isStarting = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _startChat() async {
    final phone = _phoneController.text.trim();
    final name = _nameController.text.trim();
    if (phone.isEmpty || name.isEmpty || _isStarting) {
      return;
    }

    setState(() => _isStarting = true);
    try {
      final data = await _api.resolveCustomer(phoneNumber: phone, whatsappName: name);
      final conversation = data['conversation'] as Map<String, dynamic>;
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            api: _api,
            conversationId: conversation['id'] as String,
            phoneNumber: phone,
            whatsappName: name,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      await showCopyableErrorDialog(context, error);
    } finally {
      if (mounted) {
        setState(() => _isStarting = false);
      }
    }
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const ChocolateLogo(fontSize: 22)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final isMobile = constraints.maxWidth < 720;
                  final cardWidth = isMobile
                      ? constraints.maxWidth
                      : (constraints.maxWidth - 18) / 2;
                  final cardHeight = isMobile ? null : 360.0;
                  return Wrap(
                    spacing: 18,
                    runSpacing: 18,
                    children: [
                      SizedBox(
                        width: cardWidth,
                        height: cardHeight,
                        child: BigActionCard(
                          title: 'WhatsApp Chatroom',
                          subtitle: 'Enter tester identity, then start simulation.',
                          icon: Icons.phone_in_talk,
                          iconColor: const Color(0xFF25D366),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextField(
                                controller: _phoneController,
                                decoration: const InputDecoration(
                                  labelText: 'Fake phone number',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'WhatsApp user name',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _isStarting ? null : _startChat,
                                  icon: const Icon(Icons.phone_in_talk),
                                  label: Text(_isStarting ? 'Starting...' : 'Enter Chatroom'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        height: cardHeight,
                        child: BigActionCard(
                          title: 'Accuracy Performance',
                          subtitle: 'Review positive, negative, and uncertain judgements.',
                          icon: Icons.fact_check_outlined,
                          onTap: () => _open(AccuracyScreen(api: _api)),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        height: cardHeight,
                        child: BigActionCard(
                          title: 'Token Usage',
                          subtitle: 'Track input/output tokens by date and agent.',
                          icon: Icons.paid_outlined,
                          onTap: () => _open(TokenUsageScreen(api: _api)),
                        ),
                      ),
                      SizedBox(
                        width: cardWidth,
                        height: cardHeight,
                        child: BigActionCard(
                          title: 'Chat History',
                          subtitle: 'Select one user and inspect the transcript.',
                          icon: Icons.history,
                          onTap: () => _open(ChatHistoryScreen(api: _api)),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.api,
    required this.conversationId,
    required this.phoneNumber,
    required this.whatsappName,
  });

  final ApiClient api;
  final String conversationId;
  final String phoneNumber;
  final String whatsappName;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final List<ChatMessage> _messages = [
    const ChatMessage(
      text: 'Hi, I am your Chocolate Education WhatsApp chatbot demo. Send me a message.',
      isFromUser: false,
    ),
  ];

  bool _isSending = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _isSending) {
      return;
    }

    _messageController.clear();
    setState(() {
      _messages.add(ChatMessage(text: message, isFromUser: true));
      _isSending = true;
    });

    try {
      final data = await widget.api.sendChatMessage(
        conversationId: widget.conversationId,
        message: message,
      );
      final reply = data['reply'] as String?;
      final contacts = _parseContacts(data['contacts']);

      setState(() {
        _messages.add(
          ChatMessage(
            text: (reply != null && reply.trim().isNotEmpty)
                ? reply
                : 'No chatbot reply was generated for this message.',
            isFromUser: false,
            contacts: contacts,
          ),
        );
      });
    } catch (error) {
      setState(() {
        _messages.add(
          ChatMessage(
            text:
                'Backend error: ${error.toString().replaceFirst('Exception: ', '')}',
            isFromUser: false,
          ),
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  List<TeacherContact> _parseContacts(Object? rawContacts) {
    if (rawContacts is! List) {
      return [];
    }

    return rawContacts
        .whereType<Map<String, dynamic>>()
        .map(TeacherContact.fromJson)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFE5DDD5),
      appBar: AppBar(
        backgroundColor: const Color(0xFF075E54),
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Colors.white24,
              child: Icon(Icons.smart_toy_outlined, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.whatsappName, style: const TextStyle(fontSize: 18)),
                Text(formatPhoneNumber(widget.phoneNumber), style: const TextStyle(fontSize: 12)),
              ],
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.all(16),
                itemCount: _messages.length,
                itemBuilder: (context, index) {
                  final message = _messages[_messages.length - index - 1];
                  return ChatBubble(message: message);
                },
              ),
            ),
            if (_isSending)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Bot is typing...'),
              ),
            MessageComposer(
              controller: _messageController,
              onSend: _sendMessage,
              isSending: _isSending,
            ),
          ],
        ),
      ),
    );
  }
}

class AccuracyScreen extends StatefulWidget {
  const AccuracyScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<AccuracyScreen> createState() => _AccuracyScreenState();
}

class _AccuracyScreenState extends State<AccuracyScreen> {
  List<Map<String, dynamic>> _customers = [];
  final Set<String> _selectedCustomerIds = {};
  final Set<String> _selectedClassifications = {};
  bool _isLoading = true;
  Object? _error;
  Map<String, dynamic>? _cumulativeSummaryData;
  Map<String, dynamic>? _todaySummaryData;
  List<Map<String, dynamic>> _judgements = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final customersData = await widget.api.customers('');
      final selected = _selectedCustomerIds.toList();
      final summary = await widget.api.judgementSummary(selected);
      final todaySummary = await widget.api.judgementSummaryToday(selected);
      final judgements = await widget.api.judgements(
        customerIds: selected,
        classification: _selectedClassifications.join(','),
      );
      setState(() {
        _customers = (customersData['customers'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        _cumulativeSummaryData = summary;
        _todaySummaryData = todaySummary;
        _judgements = (judgements['judgements'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
      });
    } catch (error) {
      setState(() => _error = error);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = (_cumulativeSummaryData?['summary'] as Map<String, dynamic>?) ?? {};
    final todaySummary = (_todaySummaryData?['summary'] as Map<String, dynamic>?) ?? {};
    return DashboardScaffold(
      title: 'Accuracy Performance',
      child: _buildBody(summary, todaySummary),
    );
  }

  Widget _buildBody(Map<String, dynamic> summary, Map<String, dynamic> todaySummary) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return CopyableErrorPanel(error: _error!);
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AccuracyScoreCards(summary: summary, todaySummary: todaySummary),
        const SizedBox(height: 18),
        FilterPanel(
          children: [
            CustomerDropdownFilter(
              customers: _customers,
              selectedIds: _selectedCustomerIds,
              allowAll: true,
              onChanged: _load,
            ),
            MultiSelectPopup(
              label: 'Performance result',
              allLabel: 'All results',
              options: const {
                'positive': 'Positive',
                'negative': 'Negative',
                'uncertain': 'Uncertain',
              },
              selectedIds: _selectedClassifications,
              onChanged: _load,
            ),
          ],
        ),
        const SizedBox(height: 18),
        for (final item in _judgements) JudgementResultCard(item: item),
      ],
    );
  }
}

class TokenUsageScreen extends StatefulWidget {
  const TokenUsageScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<TokenUsageScreen> createState() => _TokenUsageScreenState();
}

class _TokenUsageScreenState extends State<TokenUsageScreen> {
  List<Map<String, dynamic>> _customers = [];
  final Set<String> _selectedCustomerIds = {};
  List<Map<String, dynamic>> _summary = [];
  Map<String, dynamic> _cumulativeTotals = {};
  Map<String, dynamic> _todayTotals = {};
  String _sortOption = 'date_desc';
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final customersData = await widget.api.customers('');
      final summaryData = await widget.api.tokenUsageSummary(_selectedCustomerIds.toList());
      final cumulativeTotals = await widget.api.tokenUsageTotals(_selectedCustomerIds.toList());
      final todayTotals = await widget.api.tokenUsageTotals(
        _selectedCustomerIds.toList(),
        period: 'today',
      );
      setState(() {
        _customers = (customersData['customers'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        _summary = (summaryData['summary'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        _cumulativeTotals = cumulativeTotals['totals'] as Map<String, dynamic>;
        _todayTotals = todayTotals['totals'] as Map<String, dynamic>;
      });
    } catch (error) {
      setState(() => _error = error);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DashboardScaffold(
      title: 'Token Usage',
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return CopyableErrorPanel(error: _error!);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TokenScoreCards(
          cumulativeTotals: _cumulativeTotals,
          todayTotals: _todayTotals,
        ),
        const SizedBox(height: 18),
        FilterPanel(
          children: [
            CustomerDropdownFilter(
              customers: _customers,
              selectedIds: _selectedCustomerIds,
              allowAll: true,
              onChanged: _load,
            ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                initialValue: _sortOption,
                decoration: const InputDecoration(
                  labelText: 'Sort by',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'date_desc', child: Text('Date ▼')),
                  DropdownMenuItem(value: 'date_asc', child: Text('Date ▲')),
                  DropdownMenuItem(value: 'input_desc', child: Text('Input tokens ▼')),
                  DropdownMenuItem(value: 'input_asc', child: Text('Input tokens ▲')),
                  DropdownMenuItem(value: 'output_desc', child: Text('Output tokens ▼')),
                  DropdownMenuItem(value: 'output_asc', child: Text('Output tokens ▲')),
                  DropdownMenuItem(value: 'total_desc', child: Text('Total tokens ▼')),
                  DropdownMenuItem(value: 'total_asc', child: Text('Total tokens ▲')),
                ],
                onChanged: (value) {
                  setState(() => _sortOption = value ?? 'date_desc');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final isMobile = constraints.maxWidth < 760;
            if (isMobile) {
              return Column(
                children: [
                  for (final item in _sortedSummary())
                    TokenSummaryCard(item: item, columnTitle: _columnTitle),
                ],
              );
            }
            return Card(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columns: [
                    DataColumn(label: Text(_columnTitle('Date', 'date'))),
                    DataColumn(label: Text('WhatsApp name')),
                    DataColumn(label: Text('Phone number')),
                    DataColumn(label: Text('Agent')),
                    DataColumn(label: Text('Customer msg')),
                    DataColumn(label: Text('Bot msg')),
                    DataColumn(label: Text('Total msg')),
                    DataColumn(label: Text('Calls')),
                    DataColumn(label: Text(_columnTitle('Input tokens', 'input'))),
                    DataColumn(label: Text(_columnTitle('Output tokens', 'output'))),
                    DataColumn(label: Text(_columnTitle('Total tokens', 'total'))),
                    DataColumn(label: Text('Cost USD')),
                  ],
                  rows: [
                    for (final item in _sortedSummary())
                      DataRow(
                        cells: [
                          DataCell(Text(item['usage_date']?.toString() ?? '-')),
                          DataCell(Text(item['whatsapp_name']?.toString() ?? '-')),
                          DataCell(Text(formatPhoneNumber(item['phone_number']?.toString() ?? '-'))),
                          DataCell(Text(agentLabel(item['feature_name'] as String? ?? ''))),
                          DataCell(Text(formatNumber(item['customer_message_count']))),
                          DataCell(Text(formatNumber(item['bot_message_count']))),
                          DataCell(Text(formatNumber(item['total_message_count']))),
                          DataCell(Text(formatNumber(item['api_call_count']))),
                          DataCell(Text(formatNumber(item['prompt_tokens']))),
                          DataCell(Text(formatNumber(item['completion_tokens']))),
                          DataCell(Text(formatNumber(item['total_tokens']))),
                          DataCell(Text(item['estimated_cost_usd']?.toString() ?? '-')),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  List<Map<String, dynamic>> _sortedSummary() {
    final rows = [..._summary];
    int intValue(Map<String, dynamic> row, String key) {
      return int.tryParse('${row[key] ?? 0}') ?? 0;
    }

    rows.sort((a, b) {
      final parts = _sortOption.split('_');
      final sortBy = parts.first;
      final ascending = parts.length > 1 && parts.last == 'asc';
      final direction = ascending ? 1 : -1;
      switch (sortBy) {
        case 'input':
          return direction * intValue(a, 'prompt_tokens').compareTo(intValue(b, 'prompt_tokens'));
        case 'output':
          return direction * intValue(a, 'completion_tokens').compareTo(intValue(b, 'completion_tokens'));
        case 'total':
          return direction * intValue(a, 'total_tokens').compareTo(intValue(b, 'total_tokens'));
        case 'date':
        default:
          return direction * '${a['usage_date'] ?? ''}'.compareTo('${b['usage_date'] ?? ''}');
      }
    });
    return rows;
  }

  String _columnTitle(String label, String key) {
    final parts = _sortOption.split('_');
    final sortBy = parts.first;
    final ascending = parts.length > 1 && parts.last == 'asc';
    if (sortBy != key) {
      return label;
    }
    return '$label ${ascending ? '▲' : '▼'}';
  }
}

class ChatHistoryScreen extends StatefulWidget {
  const ChatHistoryScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  List<Map<String, dynamic>> _customers = [];
  String? _selectedCustomerId;
  Map<String, dynamic>? _selectedConversation;
  Future<Map<String, dynamic>>? _historyFuture;
  bool _isLoading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await widget.api.customers('');
      final customers = (data['customers'] as List<dynamic>).cast<Map<String, dynamic>>();
      setState(() {
        _customers = customers;
      });
      if (customers.isNotEmpty) {
        final firstCustomerId = customers.first['id'] as String;
        setState(() => _selectedCustomerId = firstCustomerId);
        await _openCustomer(firstCustomerId);
      }
    } catch (error) {
      setState(() => _error = error);
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openCustomer(String customerId) async {
    final data = await widget.api.conversations(customerId);
    final conversations = data['conversations'] as List<dynamic>;
    if (conversations.isEmpty || !mounted) {
      setState(() {
        _selectedConversation = null;
        _historyFuture = null;
      });
      return;
    }
    setState(() {
      _selectedConversation = conversations.first as Map<String, dynamic>;
      _historyFuture = widget.api.conversationHistory(_selectedConversation!['id'] as String);
    });
  }

  @override
  Widget build(BuildContext context) {
    return DashboardScaffold(
      title: 'Chat History',
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return CopyableErrorPanel(error: _error!);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        FilterPanel(
          children: [
            SingleCustomerDropdown(
              customers: _customers,
              selectedId: _selectedCustomerId,
              onChanged: (value) {
                setState(() => _selectedCustomerId = value);
                if (value != null) {
                  _openCustomer(value);
                }
              },
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (_historyFuture == null)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Select one customer to view the full WhatsApp transcript.'),
            ),
          )
        else
          FutureBuilder<Map<String, dynamic>>(
            future: _historyFuture,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return CopyableErrorPanel(error: snapshot.error!);
              }
              final messages = snapshot.data!['messages'] as List<dynamic>;
              final conversation = snapshot.data!['conversation'] as Map<String, dynamic>;
              final customer = conversation['customer'] as Map<String, dynamic>;
              if (messages.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('This customer has a conversation record, but no chat messages in the selected conversation.'),
                  ),
                );
              }
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final message in messages.cast<Map<String, dynamic>>())
                        HistoryBubble(message: message, customer: customer),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class DashboardScaffold extends StatelessWidget {
  const DashboardScaffold({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ChocolateLogo(fontSize: isMobile ? 14 : 18, compact: true),
            SizedBox(width: isMobile ? 8 : 18),
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: isMobile ? 15 : null),
              ),
            ),
          ],
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF1D2), Color(0xFFFFFBF3)],
          ),
        ),
        child: child,
      ),
    );
  }
}

class ChocolateLogo extends StatelessWidget {
  const ChocolateLogo({super.key, this.fontSize = 22, this.compact = false});

  final double fontSize;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: fontSize,
          height: fontSize,
          decoration: const BoxDecoration(
            color: Color(0xFFFFC400),
          ),
        ),
        SizedBox(width: fontSize * 0.18),
        Text(
          compact ? 'CHOCOLATE' : 'CHOCOLATE',
          style: TextStyle(
            color: chocolateBrown,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            fontSize: fontSize * 0.62,
          ),
        ),
        Text(
          ' EDUCATION',
          style: TextStyle(
            color: const Color(0xFFFFC400),
            fontWeight: FontWeight.w400,
            letterSpacing: 1.8,
            fontSize: fontSize * 0.62,
          ),
        ),
      ],
    );
  }
}

class BigActionCard extends StatelessWidget {
  const BigActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.iconColor = chocolateGold,
    this.onTap,
    this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onTap;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: iconColor.withValues(alpha: 0.16),
                child: Icon(icon, color: iconColor, size: 30),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: chocolateBrown,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 6),
              Text(subtitle),
              if (child != null) ...[
                const SizedBox(height: 14),
                child!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class FilterPanel extends StatelessWidget {
  const FilterPanel({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(spacing: 16, runSpacing: 16, children: children),
      ),
    );
  }
}

class CustomerDropdownFilter extends StatelessWidget {
  const CustomerDropdownFilter({
    super.key,
    required this.customers,
    required this.selectedIds,
    required this.onChanged,
    this.allowAll = false,
  });

  final List<Map<String, dynamic>> customers;
  final Set<String> selectedIds;
  final VoidCallback onChanged;
  final bool allowAll;

  @override
  Widget build(BuildContext context) {
    return MultiSelectPopup(
      label: 'Customer',
      allLabel: 'All customers',
      options: {
        for (final customer in customers) customer['id'] as String: customerLabel(customer),
      },
      selectedIds: selectedIds,
      onChanged: onChanged,
    );
  }
}

class MultiSelectPopup extends StatefulWidget {
  const MultiSelectPopup({
    super.key,
    required this.label,
    required this.allLabel,
    required this.options,
    required this.selectedIds,
    required this.onChanged,
  });

  final String label;
  final String allLabel;
  final Map<String, String> options;
  final Set<String> selectedIds;
  final VoidCallback onChanged;

  @override
  State<MultiSelectPopup> createState() => _MultiSelectPopupState();
}

class _MultiSelectPopupState extends State<MultiSelectPopup> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    final selectedLabel = widget.selectedIds.isEmpty
        ? widget.allLabel
        : widget.options.entries
            .where((entry) => widget.selectedIds.contains(entry.key))
            .map((entry) => entry.value)
            .join(', ');
    return SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => setState(() => _isOpen = !_isOpen),
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: widget.label,
                border: const OutlineInputBorder(),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(selectedLabel, overflow: TextOverflow.ellipsis)),
                  Icon(_isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
          if (_isOpen)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black26),
              ),
              child: MultiSelectPopupBody(
                allLabel: widget.allLabel,
                options: widget.options,
                selectedIds: widget.selectedIds,
                onDone: (draftIds) {
                  widget.selectedIds
                    ..clear()
                    ..addAll(draftIds);
                  setState(() => _isOpen = false);
                  widget.onChanged();
                },
              ),
            ),
        ],
      ),
    );
  }
}

class SingleCustomerDropdown extends StatefulWidget {
  const SingleCustomerDropdown({
    super.key,
    required this.customers,
    required this.selectedId,
    required this.onChanged,
  });

  final List<Map<String, dynamic>> customers;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  @override
  State<SingleCustomerDropdown> createState() => _SingleCustomerDropdownState();
}

class _SingleCustomerDropdownState extends State<SingleCustomerDropdown> {
  bool _isOpen = false;

  @override
  Widget build(BuildContext context) {
    Map<String, dynamic>? selectedCustomer;
    for (final customer in widget.customers) {
      if (customer['id'] == widget.selectedId) {
        selectedCustomer = customer;
        break;
      }
    }
    return SizedBox(
      width: 440,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => setState(() => _isOpen = !_isOpen),
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Customer', border: OutlineInputBorder()),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      selectedCustomer == null ? 'Select customer' : customerLabel(selectedCustomer),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(_isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
          if (_isOpen)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.black26),
              ),
              child: SingleSelectPopupBody(
                customers: widget.customers,
                selectedId: widget.selectedId,
                onDone: (draftId) {
                  setState(() => _isOpen = false);
                  widget.onChanged(draftId);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class CheckboxMenuRow extends StatelessWidget {
  const CheckboxMenuRow({
    super.key,
    required this.checked,
    required this.label,
    this.onTap,
  });

  final bool checked;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              checked ? Icons.check_box : Icons.check_box_outline_blank,
              color: checked ? chocolateGold : Colors.black54,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    );
  }
}

class MultiSelectPopupBody extends StatefulWidget {
  const MultiSelectPopupBody({
    super.key,
    required this.allLabel,
    required this.options,
    required this.selectedIds,
    required this.onDone,
  });

  final String allLabel;
  final Map<String, String> options;
  final Set<String> selectedIds;
  final ValueChanged<Set<String>> onDone;

  @override
  State<MultiSelectPopupBody> createState() => _MultiSelectPopupBodyState();
}

class _MultiSelectPopupBodyState extends State<MultiSelectPopupBody> {
  late final Set<String> _draftIds = {...widget.selectedIds};

  void _toggle(String value) {
    setState(() {
      if (value == '__all__') {
        _draftIds.clear();
      } else if (_draftIds.contains(value)) {
        _draftIds.remove(value);
      } else {
        _draftIds.add(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CheckboxMenuRow(
            checked: _draftIds.isEmpty,
            label: widget.allLabel,
            onTap: () => _toggle('__all__'),
          ),
          for (final entry in widget.options.entries)
            CheckboxMenuRow(
              checked: _draftIds.contains(entry.key),
              label: entry.value,
              onTap: () => _toggle(entry.key),
            ),
          const Divider(),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => widget.onDone(_draftIds),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

class SingleSelectPopupBody extends StatefulWidget {
  const SingleSelectPopupBody({
    super.key,
    required this.customers,
    required this.selectedId,
    required this.onDone,
  });

  final List<Map<String, dynamic>> customers;
  final String? selectedId;
  final ValueChanged<String?> onDone;

  @override
  State<SingleSelectPopupBody> createState() => _SingleSelectPopupBodyState();
}

class _SingleSelectPopupBodyState extends State<SingleSelectPopupBody> {
  late String? _draftId = widget.selectedId;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final customer in widget.customers)
            CheckboxMenuRow(
              checked: customer['id'] == _draftId,
              label: customerLabel(customer),
              onTap: () => setState(() => _draftId = customer['id'] as String),
            ),
          const Divider(),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => widget.onDone(_draftId),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

class JudgementResultCard extends StatelessWidget {
  const JudgementResultCard({super.key, required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final history = (item['history_context'] as List<dynamic>? ?? [])
        .cast<Map<String, dynamic>>();
    final classification = item['classification']?.toString() ?? '';
    final color = judgementColor(classification);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${item['classification']} - ${customerLabel(item['customer'] as Map<String, dynamic>)}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            for (final message in history)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '[${formatTimestamp(message['created_at'])}] '),
                      TextSpan(
                        text:
                            '${messageSenderLabel(message, item['customer'] as Map<String, dynamic>)}: ',
                        style: TextStyle(
                          color: message['sender'] == 'user'
                              ? chocolateRed
                              : chocolateBrown,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      TextSpan(text: '${message['message_text']}'),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text(
              'Judgement Agent comment: ${item['reason'] ?? ''}',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
              ).copyWith(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class CopyableErrorPanel extends StatelessWidget {
  const CopyableErrorPanel({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    final message = error.toString().replaceFirst('Exception: ', '');
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Error', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                SelectableText(message),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: message));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Error copied')),
                    );
                  },
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy error'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HistoryBubble extends StatelessWidget {
  const HistoryBubble({super.key, required this.message, required this.customer});

  final Map<String, dynamic> message;
  final Map<String, dynamic> customer;

  @override
  Widget build(BuildContext context) {
    final isUser = message['sender'] == 'user';
    final breakdown = (message['token_breakdown'] as Map<String, dynamic>?) ?? {};
    final chatbot = (breakdown['chatbot'] as Map<String, dynamic>?) ?? {};
    final judgement = (breakdown['judgement'] as Map<String, dynamic>?) ?? {};
    final chatbotTokens = int.tryParse('${chatbot['total'] ?? 0}') ?? 0;
    final judgementTokens = int.tryParse('${judgement['total'] ?? 0}') ?? 0;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxBubbleWidth = screenWidth < 600 ? screenWidth * 0.72 : 560.0;
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFFFFECB3) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.black12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message['message_text'] as String? ?? ''),
            if (!isUser && (chatbotTokens > 0 || judgementTokens > 0)) ...[
              const SizedBox(height: 6),
              Text(
                'Chatbot Agent tokens: input ${chatbot['input'] ?? 0}, output ${chatbot['output'] ?? 0}, total $chatbotTokens\n'
                'Judgement Agent tokens: input ${judgement['input'] ?? 0}, output ${judgement['output'] ?? 0}, total $judgementTokens',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: chocolateBrown,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              '${messageSenderLabel(message, customer)} | ${formatTimestamp(message['created_at'])}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: isUser ? chocolateRed : chocolateBrown,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class TokenSummaryCard extends StatelessWidget {
  const TokenSummaryCard({super.key, required this.item, required this.columnTitle});

  final Map<String, dynamic> item;
  final String Function(String label, String key) columnTitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${item['usage_date'] ?? '-'} | ${agentLabel(item['feature_name'] as String? ?? '')}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: chocolateBrown,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 6),
            Text('${item['whatsapp_name'] ?? '-'} (${formatPhoneNumber(item['phone_number']?.toString() ?? '-')})'),
            const Divider(),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                TokenMetric(label: 'Customer msg', value: item['customer_message_count']),
                TokenMetric(label: 'Bot msg', value: item['bot_message_count']),
                TokenMetric(label: 'Total msg', value: item['total_message_count']),
                TokenMetric(label: 'Calls', value: item['api_call_count']),
                TokenMetric(label: columnTitle('Input', 'input'), value: item['prompt_tokens']),
                TokenMetric(label: columnTitle('Output', 'output'), value: item['completion_tokens']),
                TokenMetric(label: columnTitle('Total tokens', 'total'), value: item['total_tokens']),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AccuracyScoreCards extends StatelessWidget {
  const AccuracyScoreCards({
    super.key,
    required this.summary,
    required this.todaySummary,
  });

  final Map<String, dynamic> summary;
  final Map<String, dynamic> todaySummary;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final totalCards = [
      StatCard(label: 'Total Positive', value: formatNumber(summary['positive']), color: chocolateGreen),
      StatCard(label: 'Total Negative', value: formatNumber(summary['negative']), color: chocolateRed),
      StatCard(label: 'Total Uncertain', value: formatNumber(summary['uncertain']), color: chocolateAmber),
    ];
    final todayCards = [
      StatCard(label: 'Today Positive', value: formatNumber(todaySummary['positive']), color: chocolateGreen),
      StatCard(label: 'Today Negative', value: formatNumber(todaySummary['negative']), color: chocolateRed),
      StatCard(label: 'Today Uncertain', value: formatNumber(todaySummary['uncertain']), color: chocolateAmber),
    ];

    if (!isMobile) {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [...totalCards, ...todayCards],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Column(children: totalCards)),
        const SizedBox(width: 8),
        Expanded(child: Column(children: todayCards)),
      ],
    );
  }
}

class TokenScoreCards extends StatelessWidget {
  const TokenScoreCards({
    super.key,
    required this.cumulativeTotals,
    required this.todayTotals,
  });

  final Map<String, dynamic> cumulativeTotals;
  final Map<String, dynamic> todayTotals;

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.sizeOf(context).width < 600;
    final totalCards = [
      StatCard(label: 'Total Token', value: formatNumber(cumulativeTotals['total_tokens']), color: chocolateBrown),
      StatCard(label: 'Total Input Token', value: formatNumber(cumulativeTotals['prompt_tokens']), color: chocolateGold),
      StatCard(label: 'Total Output Token', value: formatNumber(cumulativeTotals['completion_tokens']), color: chocolateRed),
    ];
    final todayCards = [
      StatCard(label: 'Today Token', value: formatNumber(todayTotals['total_tokens']), color: chocolateBrown),
      StatCard(label: 'Today Input Token', value: formatNumber(todayTotals['prompt_tokens']), color: chocolateGold),
      StatCard(label: 'Today Output Token', value: formatNumber(todayTotals['completion_tokens']), color: chocolateRed),
    ];

    if (!isMobile) {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [...totalCards, ...todayCards],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Column(children: totalCards)),
        const SizedBox(width: 8),
        Expanded(child: Column(children: todayCards)),
      ],
    );
  }
}

class TokenMetric extends StatelessWidget {
  const TokenMetric({super.key, required this.label, required this.value});

  final String label;
  final Object? value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          Text(
            formatNumber(value),
            style: const TextStyle(fontWeight: FontWeight.bold, color: chocolateBrown),
          ),
        ],
      ),
    );
  }
}

String customerLabel(Map<String, dynamic> customer) {
  return '${formatPhoneNumber(customer['phone_number']?.toString() ?? '')} - ${customer['whatsapp_name']}';
}

String messageSenderLabel(Map<String, dynamic> message, Map<String, dynamic> customer) {
  if (message['sender'] == 'user') {
    return customer['whatsapp_name']?.toString() ?? 'WhatsApp user';
  }
  if (message['sender'] == 'chatbot') {
    return 'Chatbot Agent';
  }
  return message['sender']?.toString() ?? 'system';
}

String agentLabel(String featureName) {
  switch (featureName) {
    case 'chatbot':
      return 'Chatbot Agent';
    case 'judgement':
      return 'Judgement Agent';
    default:
      return featureName;
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.color = chocolateBrown,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = screenWidth < 600 ? (screenWidth - 64) / 2 : 160.0;
    return Card(
      child: SizedBox(
        width: cardWidth.clamp(130.0, 160.0),
        child: Padding(
          padding: EdgeInsets.all(screenWidth < 600 ? 10 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (screenWidth < 600
                        ? Theme.of(context).textTheme.labelSmall
                        : Theme.of(context).textTheme.titleMedium)
                    ?.copyWith(
                      color: chocolateBrown,
                      fontWeight: FontWeight.bold,
                      fontSize: screenWidth < 600 ? 10 : null,
                    ),
              ),
              SizedBox(height: screenWidth < 600 ? 4 : 8),
              Text(
                value,
                style: (screenWidth < 600
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.headlineMedium)
                    ?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.isFromUser,
    this.contacts = const [],
  });

  final String text;
  final bool isFromUser;
  final List<TeacherContact> contacts;
}

class TeacherContact {
  const TeacherContact({
    required this.name,
    required this.phone,
    required this.subject,
    required this.organization,
  });

  factory TeacherContact.fromJson(Map<String, dynamic> json) {
    return TeacherContact(
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      subject: json['subject'] as String? ?? '',
      organization: json['organization'] as String? ?? '',
    );
  }

  final String name;
  final String phone;
  final String subject;
  final String organization;
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final alignment =
        message.isFromUser ? Alignment.centerRight : Alignment.centerLeft;
    final bubbleColor =
        message.isFromUser ? const Color(0xFFDCF8C6) : Colors.white;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final maxBubbleWidth = screenWidth < 600 ? screenWidth * 0.72 : 520.0;

    return Align(
      alignment: alignment,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message.text.trim().isNotEmpty)
              Padding(
                padding: EdgeInsets.only(
                  bottom: message.contacts.isEmpty ? 0 : 10,
                ),
                child: Text(message.text, style: const TextStyle(fontSize: 16)),
              ),
            for (final contact in message.contacts)
              TeacherContactCard(contact: contact),
          ],
        ),
      ),
    );
  }
}

class TeacherContactCard extends StatelessWidget {
  const TeacherContactCard({super.key, required this.contact});

  final TeacherContact contact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFF128C7E),
                  foregroundColor: Colors.white,
                  child: Icon(Icons.person),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        contact.subject,
                        style: const TextStyle(color: Colors.black54),
                      ),
                      Text(
                        contact.phone,
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          TextButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.person_add_alt_1),
            label: const Text('Save Contact'),
          ),
        ],
      ),
    );
  }
}

class MessageComposer extends StatelessWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.onSend,
    required this.isSending,
  });

  final TextEditingController controller;
  final VoidCallback onSend;
  final bool isSending;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFF0F0F0),
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.enter): onSend,
                const SingleActivator(LogicalKeyboardKey.numpadEnter): onSend,
              },
              child: TextField(
                controller: controller,
                enabled: !isSending,
                keyboardType: TextInputType.multiline,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Message',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            backgroundColor: const Color(0xFF128C7E),
            child: IconButton(
              color: Colors.white,
              icon: const Icon(Icons.send),
              onPressed: isSending ? null : onSend,
            ),
          ),
        ],
      ),
    );
  }
}
