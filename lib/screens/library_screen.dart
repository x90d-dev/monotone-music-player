import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../theme/monoton_theme.dart';
import '../widgets/artwork_view.dart';
import '../widgets/playing_bars.dart';
import '../widgets/playlist_sheets.dart';

class LibraryScreen extends StatefulWidget {
  final VoidCallback onOpenVoiceAgent;
  final VoidCallback onOpenNowPlaying;

  const LibraryScreen({
    super.key,
    required this.onOpenVoiceAgent,
    required this.onOpenNowPlaying,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  int _selectedFilter = 0;
  String? _selectedPlaylistId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String _formatTotalDuration(List<Track> list, bool isId) {
    final totalSec = list.fold<int>(0, (sum, t) => sum + t.duration.inSeconds);
    final hrs = totalSec ~/ 3600;
    final mins = (totalSec % 3600) ~/ 60;
    if (hrs > 0) {
      return isId ? '${hrs}j ${mins}m' : '${hrs}h ${mins}m';
    }
    return '${mins}m';
  }

  void _showPlaylistOptionsDialog(
    BuildContext context,
    AudioEngine engine,
    Playlist pl,
  ) {
    final isId = engine.language == 'id';
    final ctrl = TextEditingController(text: pl.name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isId ? 'Atur Playlist' : 'Manage Playlist',
          style: const TextStyle(
            color: MonotonTheme.cream,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: TextField(
          controller: ctrl,
          style: const TextStyle(color: MonotonTheme.textPrimary),
          decoration: InputDecoration(
            labelText: isId ? 'Nama Playlist' : 'Playlist Name',
            labelStyle: const TextStyle(color: MonotonTheme.textSecondary),
            filled: true,
            fillColor: MonotonTheme.obsidian,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: MonotonTheme.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: MonotonTheme.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: MonotonTheme.copper),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              engine.deletePlaylist(pl.id);
              setState(() {
                _selectedFilter = 0;
                _selectedPlaylistId = null;
              });
              Navigator.pop(ctx);
            },
            child: Text(
              isId ? 'Hapus' : 'Delete',
              style: const TextStyle(color: MonotonTheme.danger),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              isId ? 'Batal' : 'Cancel',
              style: const TextStyle(color: MonotonTheme.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MonotonTheme.copper,
              foregroundColor: MonotonTheme.obsidian,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              engine.renamePlaylist(pl.id, ctrl.text);
              Navigator.pop(ctx);
            },
            child: Text(
              isId ? 'Simpan' : 'Save',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ).whenComplete(ctrl.dispose);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AudioEngine>(
      builder: (context, engine, _) {
        final isId = engine.language == 'id';
        final allTracks = engine.tracks;
        final playlists = engine.playlists;

        Playlist? activePl;
        if (_selectedFilter == 3 && _selectedPlaylistId != null) {
          try {
            activePl = playlists.firstWhere((p) => p.id == _selectedPlaylistId);
          } catch (_) {
            _selectedFilter = 0;
            _selectedPlaylistId = null;
          }
        }

        final List<Track> baseList = activePl != null
            ? engine.getTracksForPlaylist(activePl.id)
            : allTracks.where((t) {
                if (_selectedFilter == 1) return t.isDownloaded;
                if (_selectedFilter == 2) return t.isFavorite;
                return true;
              }).toList();

        final filtered = baseList.where((t) {
          if (_searchQuery.isEmpty) return true;
          final q = _searchQuery.toLowerCase();
          return t.title.toLowerCase().contains(q) ||
              t.artist.toLowerCase().contains(q) ||
              t.album.toLowerCase().contains(q);
        }).toList();

        final bool canReorder =
            _searchQuery.isEmpty && (_selectedFilter == 0 || activePl != null);

        return SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Text(
                        'Monotone',
                        style: TextStyle(
                          color: MonotonTheme.cream,
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.7,
                        ),
                      ),
                    ),
                    _headerIconButton(
                      tooltip: isId ? 'Unduh Musik' : 'Download Music',
                      icon: Icons.arrow_downward_rounded,
                      onTap: () => showDownloadMusicSheet(
                        context,
                        engine,
                        targetPlaylistId: activePl?.id,
                        targetPlaylistName: activePl?.name,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _headerIconButton(
                      tooltip: isId ? 'Asisten Suara' : 'Voice',
                      icon: Icons.mic_none_rounded,
                      accentDot: true,
                      onTap: widget.onOpenVoiceAgent,
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  style: const TextStyle(
                    color: MonotonTheme.textPrimary,
                    fontSize: 14,
                  ),
                  decoration: InputDecoration(
                    hintText: isId
                        ? 'Cari lagu, artis, atau album'
                        : 'Search songs, artists, albums',
                    hintStyle: const TextStyle(
                      color: MonotonTheme.textMuted,
                      fontSize: 13.5,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: MonotonTheme.textMuted,
                      size: 20,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: MonotonTheme.textMuted,
                              size: 18,
                            ),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFF151519),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: MonotonTheme.copper.withAlpha(130),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),

              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  children: [
                    _filterPill(isId ? 'Semua' : 'All', 0),
                    const SizedBox(width: 8),
                    _filterPill(isId ? 'Unduhan' : 'Downloads', 1),
                    const SizedBox(width: 8),
                    _filterPill(isId ? 'Favorit' : 'Favorites', 2),
                    for (final pl in playlists) ...[
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => setState(() {
                          _selectedFilter = 3;
                          _selectedPlaylistId = pl.id;
                        }),
                        onLongPress: () =>
                            _showPlaylistOptionsDialog(context, engine, pl),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7.5,
                          ),
                          decoration: BoxDecoration(
                            color: (_selectedFilter == 3 &&
                                    _selectedPlaylistId == pl.id)
                                ? MonotonTheme.cream
                                : Colors.white.withAlpha(10),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            pl.name,
                            style: TextStyle(
                              color: (_selectedFilter == 3 &&
                                      _selectedPlaylistId == pl.id)
                                  ? MonotonTheme.obsidian
                                  : MonotonTheme.textPrimary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () async {
                        final created =
                            await showCreatePlaylistDialog(context, engine);
                        if (created != null && mounted) {
                          setState(() {
                            _selectedFilter = 3;
                            _selectedPlaylistId = created.id;
                          });
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(10),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          size: 18,
                          color: MonotonTheme.copperSoft,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activePl != null
                                ? activePl.name
                                : _selectedFilter == 1
                                    ? (isId ? 'Unduhan' : 'Downloads')
                                    : _selectedFilter == 2
                                        ? (isId ? 'Favorit' : 'Favorites')
                                        : (isId ? 'Semua Lagu' : 'All Tracks'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: MonotonTheme.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            filtered.isEmpty
                                ? (isId ? 'Kosong' : 'Empty')
                                : '${filtered.length} ${isId ? 'lagu' : 'tracks'} · ${_formatTotalDuration(filtered, isId)}',
                            style: const TextStyle(
                              color: MonotonTheme.textMuted,
                              fontSize: 11.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: engine.shuffleEnabled
                          ? (isId ? 'Mode Acak (Ketuk untuk Urut)' : 'Shuffle On')
                          : (isId ? 'Mode Urut (Ketuk untuk Acak)' : 'Order Mode'),
                      onPressed: engine.toggleShuffle,
                      icon: Icon(
                        engine.shuffleEnabled
                            ? Icons.shuffle_rounded
                            : Icons.format_list_numbered_rounded,
                        size: 20,
                        color: engine.shuffleEnabled
                            ? MonotonTheme.copperSoft
                            : MonotonTheme.textSecondary,
                      ),
                    ),
                    PopupMenuButton<String>(
                      tooltip: isId ? 'Opsi Pustaka' : 'Library Options',
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: MonotonTheme.textSecondary,
                        size: 22,
                      ),
                      onSelected: (val) async {
                        if (val == 'pick') {
                          final count = await engine.pickLocalAudioFiles(
                            targetPlaylistId: activePl?.id,
                          );
                          if (count > 0 && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  activePl != null
                                      ? '$count lagu ditambahkan ke "${activePl.name}".'
                                      : '$count lagu berhasil ditambahkan.',
                                ),
                              ),
                            );
                          }
                        } else if (val == 'scan') {
                          final count = await engine.scanDeviceMusic();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  count > 0
                                      ? 'Ditemukan $count lagu dari perangkat.'
                                      : 'Tidak ada lagu baru ditemukan.',
                                ),
                              ),
                            );
                          }
                        } else if (val == 'add_songs' && activePl != null) {
                          showAddSongsToPlaylistSheet(context, engine, activePl);
                        } else if (val == 'edit_pl' && activePl != null) {
                          _showPlaylistOptionsDialog(context, engine, activePl);
                        }
                      },
                      itemBuilder: (_) => [
                        if (activePl != null) ...[
                          PopupMenuItem(
                            value: 'add_songs',
                            child: Text(isId ? 'Tambah Lagu ke Playlist' : 'Add Songs to Playlist'),
                          ),
                          PopupMenuItem(
                            value: 'edit_pl',
                            child: Text(isId ? 'Ubah / Hapus Playlist' : 'Manage Playlist'),
                          ),
                        ],
                        PopupMenuItem(
                          value: 'pick',
                          child: Text(isId ? 'Tambah MP3 Lokal' : 'Add Local MP3'),
                        ),
                        PopupMenuItem(
                          value: 'scan',
                          child: Text(isId ? 'Pindai Perangkat' : 'Scan Device'),
                        ),
                      ],
                    ),
                    if (filtered.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: () async {
                          await engine.playList(
                            filtered,
                            playlistId: activePl?.id,
                            shuffle: engine.shuffleEnabled,
                          );
                          widget.onOpenNowPlaying();
                        },
                        child: Container(
                          height: 36,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: MonotonTheme.copper,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.play_arrow_rounded,
                                size: 19,
                                color: MonotonTheme.obsidian,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                isId ? 'Putar' : 'Play',
                                style: const TextStyle(
                                  color: MonotonTheme.obsidian,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const Divider(height: 1, indent: 20, endIndent: 20),

              Expanded(
                child: filtered.isEmpty
                    ? _emptyLibraryView(engine, isId, activePl)
                    : canReorder
                        ? ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(0, 6, 0, 118),
                            buildDefaultDragHandles: false,
                            proxyDecorator: (child, index, anim) {
                              return Material(
                                color: MonotonTheme.cardLight,
                                elevation: 10,
                                borderRadius: BorderRadius.circular(14),
                                child: child,
                              );
                            },
                            itemCount: filtered.length,
                            onReorder: (oldIdx, newIdx) {
                              if (activePl != null) {
                                engine.reorderPlaylistTrack(
                                  activePl.id,
                                  oldIdx,
                                  newIdx,
                                );
                              } else {
                                engine.moveTrack(oldIdx, newIdx);
                              }
                            },
                            itemBuilder: (context, idx) {
                              final track = filtered[idx];
                              return _buildTrackRow(
                                key: ValueKey('${activePl?.id ?? "all"}_${track.id}'),
                                track: track,
                                listIndex: idx,
                                contextList: filtered,
                                activePlaylist: activePl,
                                engine: engine,
                                allowReorder: true,
                                showDivider: idx < filtered.length - 1,
                              );
                            },
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(0, 6, 0, 118),
                            itemCount: filtered.length,
                            itemBuilder: (context, idx) {
                              final track = filtered[idx];
                              return _buildTrackRow(
                                key: ValueKey('filt_${track.id}'),
                                track: track,
                                listIndex: idx,
                                contextList: filtered,
                                activePlaylist: activePl,
                                engine: engine,
                                allowReorder: false,
                                showDivider: idx < filtered.length - 1,
                              );
                            },
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _headerIconButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
    bool accentDot = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(11),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: MonotonTheme.cream, size: 19),
            ),
            if (accentDot)
              Positioned(
                right: 2,
                top: 2,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: MonotonTheme.copper,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _filterPill(String label, int index) {
    final selected = _selectedFilter == index;
    return GestureDetector(
      onTap: () => setState(() {
        _selectedFilter = index;
        _selectedPlaylistId = null;
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7.5),
        decoration: BoxDecoration(
          color: selected ? MonotonTheme.cream : Colors.white.withAlpha(10),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? MonotonTheme.obsidian : MonotonTheme.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildTrackRow({
    required Key key,
    required Track track,
    required int listIndex,
    required List<Track> contextList,
    required Playlist? activePlaylist,
    required AudioEngine engine,
    required bool allowReorder,
    required bool showDivider,
  }) {
    final isCurrent = engine.currentTrack?.id == track.id;
    final masterIndex = engine.tracks.indexWhere((t) => t.id == track.id);
    final isId = engine.language == 'id';

    return Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Material(
            color: isCurrent ? const Color(0xFF1A1A20) : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                engine.playTrackInContext(
                  track,
                  contextTracks: contextList,
                  playlistId: activePlaylist?.id,
                );
                widget.onOpenNowPlaying();
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
                child: Row(
                  children: [
                    if (allowReorder)
                      ReorderableDragStartListener(
                        index: listIndex,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(
                            Icons.drag_indicator_rounded,
                            color: MonotonTheme.textMuted.withAlpha(110),
                            size: 18,
                          ),
                        ),
                      ),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        ArtworkView(track: track, size: 48, borderRadius: 10),
                        if (isCurrent)
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.black.withAlpha(135),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: PlayingBars(
                                active: engine.isPlaying,
                                barCount: 3,
                                height: 14,
                                barWidth: 2.5,
                                spacing: 2.5,
                                color: MonotonTheme.copperSoft,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: isCurrent
                                  ? MonotonTheme.copperSoft
                                  : MonotonTheme.textPrimary,
                              fontWeight:
                                  isCurrent ? FontWeight.w600 : FontWeight.w500,
                              fontSize: 14.5,
                              letterSpacing: -0.1,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  track.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: MonotonTheme.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              Text(
                                ' · ${_formatDuration(track.duration)}',
                                style: const TextStyle(
                                  color: MonotonTheme.textMuted,
                                  fontSize: 12,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (track.isFavorite)
                      const Padding(
                        padding: EdgeInsets.only(right: 2),
                        child: Icon(
                          Icons.favorite_rounded,
                          size: 14,
                          color: MonotonTheme.copper,
                        ),
                      ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_horiz_rounded,
                        color: MonotonTheme.textMuted,
                        size: 20,
                      ),
                      onSelected: (action) {
                        if (action == 'playlist') {
                          showAddToPlaylistSheet(context, engine, track);
                        } else if (action == 'remove_pl' &&
                            activePlaylist != null) {
                          engine.removeTrackFromPlaylist(
                            activePlaylist.id,
                            track.id,
                          );
                        } else if (action == 'up' && masterIndex != -1) {
                          if (activePlaylist != null && listIndex > 0) {
                            engine.reorderPlaylistTrack(
                              activePlaylist.id,
                              listIndex,
                              listIndex - 1,
                            );
                          } else {
                            engine.moveTrackUp(masterIndex);
                          }
                        } else if (action == 'down' && masterIndex != -1) {
                          if (activePlaylist != null &&
                              listIndex < contextList.length - 1) {
                            engine.reorderPlaylistTrack(
                              activePlaylist.id,
                              listIndex,
                              listIndex + 2,
                            );
                          } else {
                            engine.moveTrackDown(masterIndex);
                          }
                        } else if (action == 'top' && masterIndex != -1) {
                          if (activePlaylist != null && listIndex > 0) {
                            engine.reorderPlaylistTrack(
                              activePlaylist.id,
                              listIndex,
                              0,
                            );
                          } else {
                            engine.moveTrackToTop(masterIndex);
                          }
                        } else if (action == 'fav') {
                          engine.toggleFavorite(track.id);
                        } else if (action == 'del' && masterIndex != -1) {
                          engine.removeTrack(masterIndex);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'playlist',
                          child: Text(isId ? 'Masukkan ke Playlist' : 'Add to Playlist'),
                        ),
                        if (activePlaylist != null)
                          PopupMenuItem(
                            value: 'remove_pl',
                            child: Text(
                              isId ? 'Keluarkan dari Playlist' : 'Remove from Playlist',
                            ),
                          ),
                        PopupMenuItem(
                          value: 'up',
                          child: Text(isId ? 'Pindah Naik' : 'Move Up'),
                        ),
                        PopupMenuItem(
                          value: 'down',
                          child: Text(isId ? 'Pindah Turun' : 'Move Down'),
                        ),
                        PopupMenuItem(
                          value: 'top',
                          child: Text(isId ? 'Pindah ke #1' : 'Move to #1'),
                        ),
                        PopupMenuItem(
                          value: 'fav',
                          child: Text(
                            track.isFavorite
                                ? (isId ? 'Hapus Favorit' : 'Remove Favorite')
                                : (isId ? 'Tambah Favorit' : 'Add Favorite'),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'del',
                          child: Text(
                            isId ? 'Hapus dari Pustaka' : 'Delete from Library',
                            style: const TextStyle(color: MonotonTheme.danger),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider && !isCurrent)
          Divider(
            height: 1,
            indent: allowReorder ? 102 : 78,
            endIndent: 20,
            color: Colors.white.withAlpha(11),
          ),
      ],
    );
  }

  Widget _emptyLibraryView(
    AudioEngine engine,
    bool isId,
    Playlist? activePl,
  ) {
    if (activePl != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.queue_music_rounded,
                  size: 32,
                  color: MonotonTheme.copperSoft,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                activePl.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: MonotonTheme.cream,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isId
                    ? 'Playlist ini belum berisi lagu. Tambahkan dari pustaka atau unduh langsung.'
                    : 'This playlist is empty. Add songs from your library or download directly.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: MonotonTheme.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              ElevatedButton.icon(
                onPressed: () => showAddSongsToPlaylistSheet(context, engine, activePl),
                style: ElevatedButton.styleFrom(
                  backgroundColor: MonotonTheme.copper,
                  foregroundColor: MonotonTheme.obsidian,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 19),
                label: Text(
                  isId ? 'Tambah Lagu' : 'Add Songs',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset('assets/images/logo.png', width: 72, height: 72),
            ),
            const SizedBox(height: 20),
            Text(
              isId ? 'Pustaka masih kosong' : 'Your library is empty',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: MonotonTheme.cream,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isId
                  ? 'Tambahkan file MP3 dari perangkat atau cari dan unduh lagu.'
                  : 'Add local MP3 files or search and download songs.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: MonotonTheme.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: () => engine.pickLocalAudioFiles(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: MonotonTheme.copper,
                    foregroundColor: MonotonTheme.obsidian,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.folder_open_rounded, size: 18),
                  label: Text(
                    isId ? 'Pilih MP3' : 'Pick MP3',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => showDownloadMusicSheet(context, engine),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MonotonTheme.cream,
                    side: BorderSide(color: Colors.white.withAlpha(32)),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_downward_rounded, size: 18),
                  label: Text(isId ? 'Unduh Musik' : 'Download'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
