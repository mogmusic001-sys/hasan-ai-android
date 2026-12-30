import 'package:flutter/material.dart';

void main() => runApp(const HasanAiApp());

class HasanAiApp extends StatelessWidget {
  const HasanAiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Hasan AI',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF236B58)),
        useMaterial3: true,
      ),
      home: const ChatScreen(),
    );
  }
}

class ChatMessage {
  ChatMessage(this.text, {required this.isUser});
  final String text;
  final bool isUser;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final controller = TextEditingController();
  final messages = <ChatMessage>[
    ChatMessage('আসসালামু আলাইকুম! আমি Hasan AI। কীভাবে সাহায্য করতে পারি?', isUser: false),
  ];
  bool bengali = true;

  void send() {
    final value = controller.text.trim();
    if (value.isEmpty) return;
    setState(() {
      messages.add(ChatMessage(value, isUser: true));
      messages.add(ChatMessage(
        bengali
            ? 'তোমার বার্তাটি পেয়েছি। AI সেবা সংযুক্ত হলে আমি আরও ভালোভাবে উত্তর দিতে পারব।'
            : 'I received your message. A secure AI service will be connected in a later update.',
        isUser: false,
      ));
      controller.clear();
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [
          CircleAvatar(child: Icon(Icons.auto_awesome)),
          SizedBox(width: 10),
          Text('Hasan AI', style: TextStyle(fontWeight: FontWeight.bold)),
        ]),
        actions: [
          TextButton(
            onPressed: () => setState(() => bengali = !bengali),
            child: Text(bengali ? 'বাংলা' : 'English'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final item = messages[index];
                return Align(
                  alignment: item.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 310),
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: item.isUser
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(item.text),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => send(),
                    decoration: InputDecoration(
                      hintText: bengali ? 'এখানে লিখুন...' : 'Type a message...',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: send,
                  icon: const Icon(Icons.send_rounded),
                  tooltip: 'Send',
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
