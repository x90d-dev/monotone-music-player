import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../theme/monoton_theme.dart';
import '../widgets/mini_player.dart';
import 'library_screen.dart';
import 'now_playing_screen.dart';
import 'queue_settings_screen.dart';
import 'voice_agent_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      context.read<AudioEngine>().savePlaybackState();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isId = context.watch<AudioEngine>().language == 'id';
    final screenW = MediaQuery.sizeOf(context).width;
    final isWide = screenW > 560;

    final pages = [
      LibraryScreen(
        onOpenVoiceAgent: () => setState(() => _currentTab = 2),
        onOpenNowPlaying: () => setState(() => _currentTab = 1),
      ),
      NowPlayingScreen(
        onCollapse: () => setState(() => _currentTab = 0),
      ),
      const VoiceAgentScreen(),
      const QueueSettingsScreen(),
    ];

    final navItems = [
      _NavItemData(
        icon: Icons.library_music_outlined,
        activeIcon: Icons.library_music_rounded,
        label: isId ? 'Pustaka' : 'Library',
      ),
      _NavItemData(
        icon: Icons.play_circle_outline_rounded,
        activeIcon: Icons.play_circle_rounded,
        label: isId ? 'Putar' : 'Player',
      ),
      _NavItemData(
        icon: Icons.graphic_eq_rounded,
        activeIcon: Icons.graphic_eq_rounded,
        label: isId ? 'Suara' : 'Voice',
      ),
      _NavItemData(
        icon: Icons.queue_music_outlined,
        activeIcon: Icons.queue_music_rounded,
        label: isId ? 'Antrean' : 'Queue',
      ),
    ];

    return Scaffold(
      backgroundColor: isWide ? const Color(0xFF050507) : MonotonTheme.obsidian,
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          decoration: isWide
              ? const BoxDecoration(
                  color: MonotonTheme.obsidian,
                  border: Border.symmetric(
                    vertical: BorderSide(color: Color(0x14FFFFFF)),
                  ),
                )
              : const BoxDecoration(color: MonotonTheme.obsidian),
          child: Stack(
            children: [
              IndexedStack(
                index: _currentTab,
                children: pages,
              ),
              if (_currentTab != 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: MiniPlayer(
                    onTap: () => setState(() => _currentTab = 1),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Container(
        color: isWide ? const Color(0xFF050507) : MonotonTheme.obsidian,
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xEC0D0D10),
                    border: Border(
                      top: BorderSide(color: Colors.white.withAlpha(14)),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: SizedBox(
                      height: 62,
                      child: Row(
                        children: List.generate(navItems.length, (idx) {
                          final item = navItems[idx];
                          final active = _currentTab == idx;
                          return Expanded(
                            child: InkWell(
                              onTap: () => setState(() => _currentTab = idx),
                              splashColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    active ? item.activeIcon : item.icon,
                                    size: 22,
                                    color: active
                                        ? MonotonTheme.copperSoft
                                        : MonotonTheme.textMuted,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.label,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight:
                                          active ? FontWeight.w600 : FontWeight.w500,
                                      color: active
                                          ? MonotonTheme.cream
                                          : MonotonTheme.textMuted,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    width: active ? 4 : 0,
                                    height: active ? 4 : 0,
                                    decoration: const BoxDecoration(
                                      color: MonotonTheme.copper,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItemData({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
