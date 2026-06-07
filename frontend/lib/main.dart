import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const WhatsAppPocApp());
}

class WhatsAppPocApp extends StatelessWidget {
  const WhatsAppPocApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'WhatsApp Chatbot PoC',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF128C7E)),
        useMaterial3: true,
      ),
      home: const ChatScreen(),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static final Uri _chatEndpoint = Uri.parse(
    const String.fromEnvironment(
      'CHAT_API_URL',
      defaultValue: 'http://localhost:8000/api/chat/',
    ),
  );

  final TextEditingController _messageController = TextEditingController();
  final List<ChatMessage> _messages = [
    const ChatMessage(
      text: 'Hi, I am your WhatsApp chatbot demo. Send me a message.',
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
      final response = await http.post(
        _chatEndpoint,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'message': message}),
      );

      if (response.statusCode != 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final error =
            data['error'] as String? ?? 'Backend returned ${response.statusCode}';
        throw Exception(error);
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final reply = data['reply'] as String?;
      final contacts = _parseContacts(data['contacts']);

      if ((reply != null && reply.trim().isNotEmpty) || contacts.isNotEmpty) {
        setState(() {
          _messages.add(
            ChatMessage(
              text: reply ?? '',
              isFromUser: false,
              contacts: contacts,
            ),
          );
        });
      }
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
        title: const Row(
          children: [
            CircleAvatar(
              backgroundColor: Colors.white24,
              child: Icon(Icons.smart_toy_outlined, color: Colors.white),
            ),
            SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Chatbot PoC', style: TextStyle(fontSize: 18)),
                Text('online', style: TextStyle(fontSize: 12)),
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

    return Align(
      alignment: alignment,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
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
