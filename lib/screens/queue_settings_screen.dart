import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/audio_engine.dart';
import '../services/device_scanner.dart';
import '../services/voice_agent_service.dart';
import '../theme/monoton_theme.dart';
import '../widgets/artwork_view.dart';
import '../widgets/playing_bars.dart';

class QueueSettingsScreen extends StatefulWidget {
  const QueueSettingsScreen({super.key});

  @override
  State<QueueSettingsScreen> createState() => _QueueSettingsScreenState();
}

class _QueueSettingsScreenState extends State<QueueSettingsScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Consumer2<AudioEngine, VoiceAgentService>(
      builder: (context, engine, agent, _) {
        final isId = engine.language == 'id';
        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                child: Text(
                  _tabIndex == 0
                      ? (isId ? 'Antrean' : 'Queue')
                      : (isId ? 'Pengaturan' : 'Settings'),
                  style: const TextStyle(
                    color: MonotonTheme.cream,
                    fontSize: 25,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.7,
                  ),
                ),
              ),

              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF151519),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _segTab(isId ? 'Antrean' : 'Queue', 0),
                    _segTab(isId ? 'Pengaturan' : 'Settings', 1),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Expanded(
                child: _tabIndex == 0
                    ? _buildQueueTab(engine, isId)
                    : _buildSettingsTab(engine, agent, isId),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _segTab(String title, int index) {
    final active = _tabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _tabIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? MonotonTheme.cardLight : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: active ? MonotonTheme.cream : MonotonTheme.textMuted,
              fontSize: 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildQueueTab(AudioEngine engine, bool isId) {
    final tracks = engine.activeQueueTracks;
    final activePl = engine.activePlaylist;
    if (tracks.isEmpty) {
      return Center(
        child: Text(
          isId
              ? 'Antrean kosong. Tambahkan lagu dari Pustaka.'
              : 'Queue is empty. Add tracks from Library.',
          style: const TextStyle(color: MonotonTheme.textSecondary, fontSize: 13.5),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  activePl != null
                      ? '${activePl.name} · ${tracks.length} ${isId ? 'lagu' : 'tracks'}'
                      : '${tracks.length} ${isId ? 'lagu dalam antrean' : 'tracks in queue'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: MonotonTheme.textMuted,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              GestureDetector(
                onTap: engine.toggleShuffle,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                  decoration: BoxDecoration(
                    color: engine.shuffleEnabled
                        ? MonotonTheme.copperGlow
                        : Colors.white.withAlpha(9),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        engine.shuffleEnabled
                            ? Icons.shuffle_rounded
                            : Icons.format_list_numbered_rounded,
                        size: 13,
                        color: engine.shuffleEnabled
                            ? MonotonTheme.copperSoft
                            : MonotonTheme.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        engine.shuffleEnabled
                            ? (isId ? 'Acak' : 'Shuffle')
                            : (isId ? 'Urut' : 'Order'),
                        style: TextStyle(
                          color: engine.shuffleEnabled
                              ? MonotonTheme.copperSoft
                              : MonotonTheme.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, indent: 20, endIndent: 20),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 120),
            buildDefaultDragHandles: false,
            proxyDecorator: (child, index, anim) {
              return Material(
                color: MonotonTheme.cardLight,
                elevation: 10,
                borderRadius: BorderRadius.circular(14),
                child: child,
              );
            },
            itemCount: tracks.length,
            onReorder: (oldIdx, newIdx) {
              if (activePl != null) {
                engine.reorderPlaylistTrack(activePl.id, oldIdx, newIdx);
              } else {
                engine.moveTrack(oldIdx, newIdx);
              }
            },
            itemBuilder: (context, index) {
              final track = tracks[index];
              final isPlaying = engine.currentTrack?.id == track.id;
              return Column(
                key: ValueKey('q_${activePl?.id ?? "all"}_${track.id}'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: Material(
                      color: isPlaying
                          ? const Color(0xFF1A1A20)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => engine.playById(track.id),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                          child: Row(
                            children: [
                              ReorderableDragStartListener(
                                index: index,
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: Icon(
                                    Icons.drag_indicator_rounded,
                                    color: MonotonTheme.textMuted.withAlpha(110),
                                    size: 18,
                                  ),
                                ),
                              ),
                              SizedBox(
                                width: 22,
                                child: isPlaying
                                    ? Center(
                                        child: PlayingBars(
                                          active: engine.isPlaying,
                                          barCount: 3,
                                          height: 11,
                                          barWidth: 2,
                                          spacing: 1.8,
                                          color: MonotonTheme.copperSoft,
                                        ),
                                      )
                                    : Text(
                                        '${index + 1}'.padLeft(2, '0'),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: MonotonTheme.textMuted,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 11.5,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 10),
                              ArtworkView(track: track, size: 42, borderRadius: 9),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      track.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: isPlaying
                                            ? MonotonTheme.copperSoft
                                            : MonotonTheme.textPrimary,
                                        fontWeight: isPlaying
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      track.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: MonotonTheme.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: isId ? 'Naik' : 'Up',
                                visualDensity: VisualDensity.compact,
                                onPressed: index > 0
                                    ? () {
                                        if (activePl != null) {
                                          engine.reorderPlaylistTrack(
                                            activePl.id,
                                            index,
                                            index - 1,
                                          );
                                        } else {
                                          engine.moveTrackUp(index);
                                        }
                                      }
                                    : null,
                                icon: const Icon(
                                  Icons.keyboard_arrow_up_rounded,
                                  size: 20,
                                ),
                              ),
                              IconButton(
                                tooltip: isId ? 'Turun' : 'Down',
                                visualDensity: VisualDensity.compact,
                                onPressed: index < tracks.length - 1
                                    ? () {
                                        if (activePl != null) {
                                          engine.reorderPlaylistTrack(
                                            activePl.id,
                                            index,
                                            index + 2,
                                          );
                                        } else {
                                          engine.moveTrackDown(index);
                                        }
                                      }
                                    : null,
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (index < tracks.length - 1 && !isPlaying)
                    Divider(
                      height: 1,
                      indent: 114,
                      endIndent: 20,
                      color: Colors.white.withAlpha(11),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsTab(
    AudioEngine engine,
    VoiceAgentService agent,
    bool isId,
  ) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 128),
      children: [
        _sectionLabel(isId ? 'Pemutaran' : 'Playback'),
        _groupedCard([
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            title: Text(
              isId ? 'Putar acak' : 'Shuffle playback',
              style: const TextStyle(
                color: MonotonTheme.textPrimary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Text(
              isId
                  ? 'Nonaktif untuk memutar sesuai urutan daftar'
                  : 'Turn off to play sequentially',
              style: const TextStyle(
                color: MonotonTheme.textSecondary,
                fontSize: 12,
              ),
            ),
            value: engine.shuffleEnabled,
            onChanged: engine.setShuffle,
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const Icon(
              Icons.language_rounded,
              color: MonotonTheme.textSecondary,
              size: 20,
            ),
            title: Text(
              isId ? 'Bahasa' : 'Language',
              style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 14),
            ),
            trailing: GestureDetector(
              onTap: () =>
                  engine.setLanguage(engine.language == 'id' ? 'en' : 'id'),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  engine.language == 'id' ? 'Indonesia' : 'English',
                  style: const TextStyle(
                    color: MonotonTheme.copperSoft,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const Icon(
              Icons.graphic_eq_rounded,
              color: MonotonTheme.textSecondary,
              size: 20,
            ),
            title: Text(
              isId ? 'Kualitas audio' : 'Audio quality',
              style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 14),
            ),
            trailing: Text(
              engine.audioQuality,
              style: const TextStyle(
                color: MonotonTheme.textMuted,
                fontSize: 12.5,
              ),
            ),
          ),
        ]),

        const SizedBox(height: 22),
        _sectionLabel(isId ? 'Penyimpanan & Layanan' : 'Storage & Services'),
        _groupedCard([
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const Icon(
              Icons.folder_outlined,
              color: MonotonTheme.textSecondary,
              size: 20,
            ),
            title: Text(
              isId ? 'Lokasi unduhan' : 'Download folder',
              style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 14),
            ),
            subtitle: Text(
              engine.storagePath,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: MonotonTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: Icon(
              Icons.cloud_outlined,
              color: agent.backendOnline
                  ? MonotonTheme.success
                  : MonotonTheme.textSecondary,
              size: 20,
            ),
            title: Text(
              isId ? 'Server unduhan lokal' : 'Local download server',
              style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 14),
            ),
            subtitle: Text(
              agent.backendOnline
                  ? (isId ? 'Terhubung · 127.0.0.1:8765' : 'Connected · 127.0.0.1:8765')
                  : (isId ? 'Mode mandiri aktif' : 'Standalone mode active'),
              style: const TextStyle(
                color: MonotonTheme.textSecondary,
                fontSize: 12,
              ),
            ),
            trailing: IconButton(
              icon: const Icon(
                Icons.refresh_rounded,
                color: MonotonTheme.textSecondary,
                size: 20,
              ),
              onPressed: () => agent.refreshBackendAndLibrary(engine),
            ),
          ),
          const Divider(height: 1, indent: 16),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const Icon(
              Icons.shield_outlined,
              color: MonotonTheme.textSecondary,
              size: 20,
            ),
            title: Text(
              isId ? 'Izin penyimpanan' : 'Storage permission',
              style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 14),
            ),
            trailing: TextButton(
              onPressed: () async {
                await DeviceScanner.requestFullStoragePermission();
                await engine.scanDeviceMusic();
              },
              child: Text(
                isId ? 'Izinkan' : 'Grant',
                style: const TextStyle(
                  color: MonotonTheme.copperSoft,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ]),

        const SizedBox(height: 18),

        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: () async {
              await agent.refreshBackendAndLibrary(engine);
              final found = await engine.scanDeviceMusic();
              if (found == 0 && context.mounted) {
                await engine.pickAndScanFolder();
              }
            },
            style: TextButton.styleFrom(
              foregroundColor: MonotonTheme.cream,
              backgroundColor: Colors.white.withAlpha(10),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(
              Icons.refresh_rounded,
              color: MonotonTheme.copperSoft,
              size: 19,
            ),
            label: Text(
              isId ? 'Pindai ulang pustaka' : 'Rescan library',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
          ),
        ),

        const SizedBox(height: 24),

        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset('assets/images/logo.png', width: 26, height: 26),
              ),
              const SizedBox(width: 10),
              const Text(
                'Monoton · v1.0.0',
                style: TextStyle(
                  color: MonotonTheme.textMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: MonotonTheme.textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _groupedCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: MonotonTheme.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: MonotonTheme.hairline),
      ),
      child: Column(children: children),
    );
  }
}
