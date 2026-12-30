import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() => runApp(const HasanAiApp());

class HasanAiApp extends StatelessWidget {
  const HasanAiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Hasan AI',
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF236B58)), useMaterial3: true),
    home: const ChatScreen(),
  );
}

class ChatMessage {
  ChatMessage({required this.text, required this.isUser, this.imagePath});
  final String text;
  final bool isUser;
  final String? imagePath;
  Map<String, dynamic> toJson() => {'text': text, 'isUser': isUser};
  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    text: json['text'] as String? ?? '',
    isUser: json['isUser'] as bool? ?? false,
  );
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  final picker = ImagePicker();
  final speech = stt.SpeechToText();
  final tts = FlutterTts();
  final messages = <ChatMessage>[];
  bool bengali = true, speechReady = false, listening = false, sending = false;
  static const String apiUrl = 'https://hasan-ai-api.mogmusic001.workers.dev';
  String? imagePath;

  @override
  void initState() {
    super.initState();
    restoreChat();
    initSpeech();
  }

  Future<void> restoreChat() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('hasan_ai_chat') ?? [];
    if (!mounted) return;
    setState(() {
      messages.addAll(saved.map((s) => ChatMessage.fromJson(jsonDecode(s) as Map<String, dynamic>)));
      if (messages.isEmpty) {
        messages.add(ChatMessage(text: 'আসসালামু আলাইকুম! আমি Hasan AI। কীভাবে সাহায্য করতে পারি?', isUser: false));
      }
    });
  }

  Future<void> saveChat() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('hasan_ai_chat', messages.map((m) => jsonEncode(m.toJson())).toList());
  }

  Future<void> initSpeech() async {
    speechReady = await speech.initialize(
      onStatus: (s) { if (mounted) setState(() => listening = s == 'listening'); },
      onError: (_) { if (mounted) setState(() => listening = false); },
    );
    if (mounted) setState(() {});
  }

  Future<void> toggleMic() async {
    if (!speechReady) await initSpeech();
    if (!speechReady) {
      notice(bengali ? 'এই ডিভাইসে ভয়েস ইনপুট পাওয়া যাচ্ছে না।' : 'Speech input is unavailable on this device.');
      return;
    }
    if (listening) {
      await speech.stop();
    } else {
      await speech.listen(
        localeId: bengali ? 'bn_BD' : 'en_US',
        onResult: (r) {
          input.text = r.recognizedWords;
          input.selection = TextSelection.collapsed(offset: input.text.length);
        },
      );
    }
  }

  Future<void> attachImage() async {
    final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80, maxWidth: 1800);
    if (file != null && mounted) setState(() => imagePath = file.path);
  }

  void notice(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> send() async {
    final text = input.text.trim();
    if (sending || (text.isEmpty && imagePath == null)) return;

    if (text.isEmpty && imagePath != null) {
      notice(bengali
        ? 'ছবি সংযুক্ত হয়েছে, তবে ছবি বিশ্লেষণ এখনো যুক্ত হয়নি। ছবির বিষয়ে প্রশ্ন লিখে পাঠাও।'
        : 'Image is attached, but image analysis is not connected yet. Please include a text question.');
      return;
    }

    final attachedPath = imagePath;
    setState(() {
      messages.add(ChatMessage(text: text, isUser: true, imagePath: attachedPath));
      messages.add(ChatMessage(
        text: bengali ? 'উত্তর তৈরি হচ্ছে…' : 'Thinking…',
        isUser: false,
      ));
      input.clear();
      imagePath = null;
      sending = true;
    });
    await saveChat();

    try {
      final client = HttpClient();
      try {
        String? answer;
        String? lastError;
        // Retry temporary provider overloads and gateway errors with backoff.
        for (var attempt = 0; attempt < 3; attempt++) {
          try {
            final request = await client.postUrl(Uri.parse(apiUrl));
            request.headers.contentType = ContentType.json;
            request.add(utf8.encode(jsonEncode({'message': text})));
            final response = await request.close().timeout(const Duration(seconds: 60));
            final responseText = await response.transform(utf8.decoder).join();
            Map<String, dynamic> data;
            try {
              data = jsonDecode(responseText) as Map<String, dynamic>;
            } catch (_) {
              throw Exception('AI server returned an invalid response (HTTP ${response.statusCode})');
            }
            final serverError = data['error']?.toString() ?? data['message']?.toString() ?? '';
            final candidate = data['reply']?.toString() ?? '';
            final temporary = response.statusCode == 429 ||
                response.statusCode == 500 ||
                response.statusCode == 502 ||
                response.statusCode == 503 ||
                response.statusCode == 504 ||
                serverError.toLowerCase().contains('high demand') ||
                serverError.toLowerCase().contains('temporar') ||
                serverError.toLowerCase().contains('overload');
            if (response.statusCode >= 200 && response.statusCode < 300 && candidate.isNotEmpty) {
              answer = candidate;
              break;
            }
            lastError = serverError.isNotEmpty ? serverError : 'HTTP ${response.statusCode}';
            if (!temporary || attempt == 2) break;
          } catch (e) {
            lastError = e.toString();
            final message = lastError.toLowerCase();
            final temporary = message.contains('timeout') ||
                message.contains('socket') ||
                message.contains('high demand') ||
                message.contains('temporar') ||
                message.contains('overload');
            if (!temporary || attempt == 2) break;
          }
          await Future.delayed(Duration(seconds: 2 * (attempt + 1)));
        }
        if (answer == null || answer.isEmpty) {
          throw Exception(lastError ?? 'AI did not return a reply');
        }
        if (mounted) {
          setState(() {
            messages[messages.length - 1] = ChatMessage(text: answer!, isUser: false);
          });
        }
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          messages[messages.length - 1] = ChatMessage(
            text: (bengali ? 'দুঃখিত, AI সার্ভারে সমস্যা হয়েছে: ' : 'AI server error: ') + e.toString(),
            isUser: false,
          );
        });
      }
    } finally {
      if (mounted) setState(() => sending = false);
      await saveChat();
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent + 240, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    }
  }

  Future<void> readAloud(String text) async {
    await tts.setLanguage(bengali ? 'bn-BD' : 'en-US');
    await tts.speak(text);
  }

  Future<void> newChat() async {
    setState(() {
      messages
        ..clear()
        ..add(ChatMessage(text: bengali ? 'নতুন কথোপকথন শুরু হলো। কী জানতে চাও?' : 'New conversation. What would you like to know?', isUser: false));
    });
    await saveChat();
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    speech.stop();
    tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(children: [CircleAvatar(child: Icon(Icons.auto_awesome)), SizedBox(width: 10), Text('Hasan AI')]),
      actions: [
        IconButton(onPressed: newChat, tooltip: 'New chat', icon: const Icon(Icons.add_comment_outlined)),
        TextButton(onPressed: () => setState(() => bengali = !bengali), child: Text(bengali ? 'বাংলা' : 'English')),
      ],
    ),
    body: Column(children: [
      Container(
        width: double.infinity, margin: const EdgeInsets.fromLTRB(12, 8, 12, 0), padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
        child: Text(bengali ? 'Gemini AI সংযুক্ত • ছবি বিশ্লেষণ পরের ধাপে' : 'Gemini AI connected • Image analysis coming next', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      ),
      Expanded(child: ListView.builder(
        controller: scroll, padding: const EdgeInsets.all(16), itemCount: messages.length,
        itemBuilder: (context, i) {
          final m = messages[i];
          return Align(
            alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 320), margin: const EdgeInsets.symmetric(vertical: 6), padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(color: m.isUser ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (m.imagePath != null && File(m.imagePath!).existsSync())
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.file(File(m.imagePath!), height: 170, fit: BoxFit.cover)),
                Text(m.text),
                if (!m.isUser) Align(alignment: Alignment.centerRight, child: IconButton(visualDensity: VisualDensity.compact, onPressed: () => readAloud(m.text), icon: const Icon(Icons.volume_up_outlined))),
              ]),
            ),
          );
        },
      )),
      if (imagePath != null)
        Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 6), child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(imagePath!), width: 58, height: 58, fit: BoxFit.cover)),
          const SizedBox(width: 8), Expanded(child: Text(bengali ? 'ছবি সংযুক্ত হয়েছে' : 'Image attached')),
          IconButton(onPressed: () => setState(() => imagePath = null), icon: const Icon(Icons.close)),
        ])),
      SafeArea(child: Padding(padding: const EdgeInsets.fromLTRB(6, 5, 8, 10), child: Row(children: [
        IconButton(onPressed: attachImage, tooltip: 'Attach image', icon: const Icon(Icons.image_outlined)),
        IconButton(onPressed: toggleMic, tooltip: 'Voice input', color: listening ? Colors.red : null, icon: Icon(listening ? Icons.mic : Icons.mic_none)),
        Expanded(child: TextField(
          controller: input, minLines: 1, maxLines: 4, textInputAction: TextInputAction.send, onSubmitted: (_) => send(),
          decoration: InputDecoration(hintText: bengali ? 'এখানে লিখুন...' : 'Type a message...', border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)), contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
        )),
        const SizedBox(width: 6),
        IconButton.filled(onPressed: send, icon: const Icon(Icons.send_rounded)),
      ]))),
    ]),
  );
}
