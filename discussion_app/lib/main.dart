import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/api_service.dart';
import 'services/database_service.dart';
import 'providers/conversation_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/chat_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize core services
  final apiService = ApiService();
  final databaseService = DatabaseService();

  runApp(
    MultiProvider(
      providers: [
        Provider<ApiService>.value(value: apiService),
        Provider<DatabaseService>.value(value: databaseService),
        ChangeNotifierProvider(
          create: (_) => SettingsProvider(apiService: apiService),
        ),
        ChangeNotifierProvider(
          create: (ctx) {
            final cp = ConversationProvider(
              apiService: apiService,
              databaseService: databaseService,
            );
            // 绑定设置，以便在发送消息时读取系统提示词
            final sp = ctx.read<SettingsProvider>();
            cp.bindSettings(sp);
            return cp;
          },
        ),
      ],
      child: const DiscussionApp(),
    ),
  );
}

class DiscussionApp extends StatefulWidget {
  const DiscussionApp({super.key});

  @override
  State<DiscussionApp> createState() => _DiscussionAppState();
}

class _DiscussionAppState extends State<DiscussionApp> {
  bool _settingsReady = false;

  @override
  void initState() {
    super.initState();
    // 等待设置加载完成后再显示主界面
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await context.read<SettingsProvider>().loadSettings();
      if (mounted) setState(() => _settingsReady = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_settingsReady) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: const Scaffold(
          body: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    return MaterialApp(
      title: 'Discussion',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9CDCFE),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: Colors.white,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF9CDCFE),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: const ChatScreen(),
    );
  }
}
