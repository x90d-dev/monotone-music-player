import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../services/voice_agent_service.dart';
import '../theme/monoton_theme.dart';
import '../widgets/playlist_sheets.dart';
import '../widgets/voice_wave_visualizer.dart';

class VoiceAgentScreen extends StatefulWidget {
  const VoiceAgentScreen({super.key});

  @override
  State<VoiceAgentScreen> createState() => _VoiceAgentScreenState();
}

class _VoiceAgentScreenState extends State<VoiceAgentScreen> {
  final TextEditingController _cmdController = TextEditingController();

  @override
  void dispose() {
    _cmdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<VoiceAgentService, AudioEngine>(
      builder: (context, agent, engine, _) {
        final isId = engine.language == 'id';
        final isListening = agent.state == VoiceAgentState.listening ||
            agent.state == VoiceAgentState.greeting;

        String headline;
        switch (agent.state) {
          case VoiceAgentState.greeting:
            headline = isId ? 'Halo...' : 'Hello...';
            break;
          case VoiceAgentState.listening:
            headline = isId ? 'Mendengarkan' : 'Listening';
            break;
          case VoiceAgentState.processing:
            headline = isId ? 'Memproses' : 'Processing';
            break;
          case VoiceAgentState.downloading:
            headline = isId ? 'Mengunduh' : 'Downloading';
            break;
          case VoiceAgentState.completed:
            headline = isId ? 'Selesai' : 'Done';
            break;
          case VoiceAgentState.notFound:
            headline = isId ? 'Tidak ditemukan' : 'Not found';
            break;
          case VoiceAgentState.idle:
            headline = isId ? 'Perintah Suara' : 'Voice Control';
            break;
        }

        return SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 126),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isId ? 'Suara' : 'Voice',
                      style: const TextStyle(
                        color: MonotonTheme.cream,
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.7,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: agent.backendOnline
                                  ? MonotonTheme.success
                                  : MonotonTheme.copperSoft,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            agent.backendOnline
                                ? 'Online'
                                : (isId ? 'Mandiri' : 'Standalone'),
                            style: const TextStyle(
                              color: MonotonTheme.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                VoiceWaveVisualizer(
                  active: isListening || agent.state == VoiceAgentState.downloading,
                ),

                const SizedBox(height: 8),

                Text(
                  headline,
                  style: const TextStyle(
                    color: MonotonTheme.cream,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    agent.transcript.isNotEmpty
                        ? '“${agent.transcript}”'
                        : agent.statusMessage,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: MonotonTheme.textSecondary,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                if (agent.state == VoiceAgentState.downloading ||
                    agent.downloadProgress > 0)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 22),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: MonotonTheme.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: MonotonTheme.hairline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                agent.statusMessage,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: MonotonTheme.textPrimary,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${agent.downloadProgress}%',
                              style: const TextStyle(
                                color: MonotonTheme.copperSoft,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (agent.downloadProgress / 100.0).clamp(0.0, 1.0),
                            minHeight: 3,
                            backgroundColor: Colors.white.withAlpha(16),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              MonotonTheme.copper,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                GestureDetector(
                  onTap: () => agent.startVoiceSession(engine),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isListening ? MonotonTheme.copper : MonotonTheme.card,
                      border: Border.all(
                        color: isListening
                            ? MonotonTheme.copperSoft
                            : Colors.white.withAlpha(28),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isListening
                              ? MonotonTheme.copper.withAlpha(90)
                              : Colors.black.withAlpha(110),
                          blurRadius: isListening ? 32 : 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Icon(
                      isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 32,
                      color: isListening ? MonotonTheme.obsidian : MonotonTheme.cream,
                    ),
                  ),
                ),

                const SizedBox(height: 12),
                Text(
                  isId
                      ? 'Ketuk mikrofon dan sebutkan judul lagu'
                      : 'Tap microphone and say a song title',
                  style: const TextStyle(
                    color: MonotonTheme.textMuted,
                    fontSize: 12,
                  ),
                ),

                const SizedBox(height: 28),

                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _cmdController,
                        style: const TextStyle(
                          color: MonotonTheme.textPrimary,
                          fontSize: 13.5,
                        ),
                        decoration: InputDecoration(
                          hintText: isId
                              ? 'Ketik judul lagu...'
                              : 'Type a song title...',
                          hintStyle: const TextStyle(
                            color: MonotonTheme.textMuted,
                            fontSize: 13,
                          ),
                          filled: true,
                          fillColor: const Color(0xFF151519),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: MonotonTheme.copper.withAlpha(130),
                            ),
                          ),
                        ),
                        onSubmitted: (val) {
                          agent.executeTextCommand(val, engine);
                          _cmdController.clear();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton(
                      onPressed: () {
                        agent.executeTextCommand(_cmdController.text, engine);
                        _cmdController.clear();
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: MonotonTheme.copper,
                        foregroundColor: MonotonTheme.obsidian,
                        fixedSize: const Size(46, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_upward_rounded, size: 22),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => showDownloadMusicSheet(
                      context,
                      engine,
                      targetPlaylistId: engine.activePlaylistId,
                      targetPlaylistName: engine.activePlaylist?.name,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: MonotonTheme.cream,
                      backgroundColor: Colors.white.withAlpha(9),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(
                      Icons.search_rounded,
                      size: 18,
                      color: MonotonTheme.copperSoft,
                    ),
                    label: Text(
                      isId ? 'Cari & pilih lagu manual' : 'Search & pick manually',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _quickCmd(
                      isId ? 'Putar berurutan' : 'Play in order',
                      agent,
                      engine,
                    ),
                    _quickCmd(
                      isId ? 'Putar acak' : 'Shuffle',
                      agent,
                      engine,
                    ),
                    _quickCmd(
                      isId ? 'Mode slowed' : 'Slowed mode',
                      agent,
                      engine,
                    ),
                    _quickCmd(
                      isId ? 'Normal' : 'Normal speed',
                      agent,
                      engine,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _quickCmd(String cmd, VoiceAgentService agent, AudioEngine engine) {
    return GestureDetector(
      onTap: () => agent.executeTextCommand(cmd, engine),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          cmd,
          style: const TextStyle(
            color: MonotonTheme.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
