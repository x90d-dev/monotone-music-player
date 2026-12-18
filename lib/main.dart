import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'screens/splash_screen.dart';
import 'services/audio_engine.dart';
import 'services/voice_agent_service.dart';
import 'theme/monoton_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MonotonApp());
}

class MonotonApp extends StatelessWidget {
  const MonotonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AudioEngine()),
        ChangeNotifierProvider(create: (_) => VoiceAgentService()),
      ],
      child: MaterialApp(
        title: 'Monoton',
        debugShowCheckedModeBanner: false,
        theme: MonotonTheme.darkTheme,
        home: const SplashScreen(),
      ),
    );
  }
}
