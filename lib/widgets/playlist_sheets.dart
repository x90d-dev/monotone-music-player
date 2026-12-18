import 'package:flutter/material.dart';
import '../models/track.dart';
import '../services/audio_engine.dart';
import '../services/music_download_service.dart';
import '../theme/monoton_theme.dart';
import 'artwork_view.dart';

Future<Playlist?> showCreatePlaylistDialog(
  BuildContext context,
  AudioEngine engine, {
  String? initialTrackId,
}) async {
  final isId = engine.language == 'id';
  final controller = TextEditingController();
  return showDialog<Playlist>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: MonotonTheme.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: MonotonTheme.border),
      ),
      title: Text(
        isId ? 'Buat Playlist Baru' : 'New Playlist',
        style: const TextStyle(color: MonotonTheme.cream, fontWeight: FontWeight.w700),
      ),
      content: TextField(
        controller: controller,
        autofocus: true,
        style: const TextStyle(color: MonotonTheme.textPrimary),
        decoration: InputDecoration(
          hintText: isId ? 'Misal: Santai Malam, Jogging...' : 'e.g. Chill Night, Workout...',
          hintStyle: const TextStyle(color: MonotonTheme.textMuted),
          filled: true,
          fillColor: MonotonTheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: MonotonTheme.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: MonotonTheme.copper),
          ),
        ),
        onSubmitted: (val) {
          final pl = engine.createPlaylist(
            val,
            initialTrackIds: initialTrackId != null ? [initialTrackId] : null,
          );
          Navigator.pop(ctx, pl);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(isId ? 'Batal' : 'Cancel', style: const TextStyle(color: MonotonTheme.textSecondary)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: MonotonTheme.copper,
            foregroundColor: MonotonTheme.obsidian,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: () {
            final pl = engine.createPlaylist(
              controller.text,
              initialTrackIds: initialTrackId != null ? [initialTrackId] : null,
            );
            Navigator.pop(ctx, pl);
          },
          child: Text(isId ? 'Buat' : 'Create', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
}

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  AudioEngine engine,
  Track track,
) async {
  final isId = engine.language == 'id';
  await showModalBottomSheet(
    context: context,
    backgroundColor: MonotonTheme.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final playlists = engine.playlists;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MonotonTheme.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    ArtworkView(track: track, size: 42, borderRadius: 8),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isId ? 'Masukkan ke Playlist' : 'Add to Playlist',
                            style: const TextStyle(
                              color: MonotonTheme.cream,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: MonotonTheme.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: MonotonTheme.copper),
                  ),
                  leading: const Icon(Icons.add_circle_outline_rounded, color: MonotonTheme.copper),
                  title: Text(
                    isId ? 'Buat Playlist Baru & Masukkan Lagu Ini' : 'Create New Playlist & Add',
                    style: const TextStyle(
                      color: MonotonTheme.copperSoft,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  onTap: () async {
                    final created = await showCreatePlaylistDialog(
                      context,
                      engine,
                      initialTrackId: track.id,
                    );
                    if (created != null) {
                      setSheetState(() {});
                    }
                  },
                ),
                const SizedBox(height: 10),
                if (playlists.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text(
                        isId
                            ? 'Belum ada playlist. Ketuk tombol di atas untuk membuat.'
                            : 'No playlists yet. Tap above to create one.',
                        style: const TextStyle(color: MonotonTheme.textMuted, fontSize: 13),
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: playlists.length,
                      itemBuilder: (_, i) {
                        final pl = playlists[i];
                        final checked = engine.isTrackInPlaylist(pl.id, track.id);
                        return CheckboxListTile(
                          value: checked,
                          activeColor: MonotonTheme.copper,
                          checkColor: MonotonTheme.obsidian,
                          title: Text(
                            pl.name,
                            style: const TextStyle(
                              color: MonotonTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${pl.trackIds.length} ${isId ? "lagu" : "tracks"}',
                            style: const TextStyle(color: MonotonTheme.textSecondary, fontSize: 12),
                          ),
                          onChanged: (_) {
                            engine.toggleTrackInPlaylist(pl.id, track.id);
                            setSheetState(() {});
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showAddSongsToPlaylistSheet(
  BuildContext context,
  AudioEngine engine,
  Playlist playlist,
) async {
  final isId = engine.language == 'id';
  final selectedIds = <String>{...playlist.trackIds};
  String search = '';

  await showModalBottomSheet(
    context: context,
    backgroundColor: MonotonTheme.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final filtered = engine.tracks.where((t) {
          if (search.isEmpty) return true;
          final q = search.toLowerCase();
          return t.title.toLowerCase().contains(q) || t.artist.toLowerCase().contains(q);
        }).toList();

        return DraggableScrollableSheet(
          initialChildSize: 0.82,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, scrollCtrl) => Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MonotonTheme.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  isId ? 'Tambah Lagu ke "${playlist.name}"' : 'Add Songs to "${playlist.name}"',
                  style: const TextStyle(
                    color: MonotonTheme.cream,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final added = await engine.pickLocalAudioFiles(targetPlaylistId: playlist.id);
                          if (added > 0) {
                            selectedIds.addAll(playlist.trackIds);
                            setSheetState(() {});
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MonotonTheme.cream,
                          side: const BorderSide(color: MonotonTheme.border),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.folder_open_rounded, size: 17, color: MonotonTheme.copper),
                        label: Text(
                          isId ? 'Dari MP3 HP' : 'Local MP3',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await showDownloadMusicSheet(
                            context,
                            engine,
                            targetPlaylistId: playlist.id,
                            targetPlaylistName: playlist.name,
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: MonotonTheme.cream,
                          side: const BorderSide(color: MonotonTheme.copper),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.cloud_download_rounded, size: 17, color: MonotonTheme.copper),
                        label: Text(
                          isId ? 'Download Lagu' : 'Download Song',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (v) => setSheetState(() => search = v),
                  style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: isId ? 'Cari lagu di pustaka...' : 'Search library...',
                    hintStyle: const TextStyle(color: MonotonTheme.textMuted),
                    prefixIcon: const Icon(Icons.search_rounded, color: MonotonTheme.textSecondary),
                    filled: true,
                    fillColor: MonotonTheme.card,
                    contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: MonotonTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: MonotonTheme.border),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text(
                            isId ? 'Tidak ada lagu yang cocok.' : 'No matching tracks.',
                            style: const TextStyle(color: MonotonTheme.textMuted),
                          ),
                        )
                      : ListView.builder(
                          controller: scrollCtrl,
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final t = filtered[idx];
                            final checked = selectedIds.contains(t.id);
                            return CheckboxListTile(
                              value: checked,
                              activeColor: MonotonTheme.copper,
                              checkColor: MonotonTheme.obsidian,
                              contentPadding: EdgeInsets.zero,
                              secondary: ArtworkView(track: t, size: 42, borderRadius: 8),
                              title: Text(
                                t.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: MonotonTheme.textPrimary,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                t.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: MonotonTheme.textSecondary, fontSize: 11),
                              ),
                              onChanged: (val) {
                                setSheetState(() {
                                  if (val == true) {
                                    selectedIds.add(t.id);
                                  } else {
                                    selectedIds.remove(t.id);
                                  }
                                });
                              },
                            );
                          },
                        ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MonotonTheme.copper,
                      foregroundColor: MonotonTheme.obsidian,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      for (final id in List<String>.from(playlist.trackIds)) {
                        if (!selectedIds.contains(id)) {
                          engine.removeTrackFromPlaylist(playlist.id, id);
                        }
                      }
                      engine.addTracksToPlaylist(playlist.id, selectedIds.toList());
                      Navigator.pop(ctx);
                    },
                    child: Text(
                      isId
                          ? 'Simpan (${selectedIds.length} Lagu)'
                          : 'Save (${selectedIds.length} Tracks)',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showDownloadMusicSheet(
  BuildContext context,
  AudioEngine engine, {
  String? targetPlaylistId,
  String? targetPlaylistName,
}) async {
  final isId = engine.language == 'id';
  final service = MusicDownloadService();
  final queryCtrl = TextEditingController();
  bool isSearching = false;
  bool isDownloading = false;
  int progress = 0;
  String statusMsg = '';
  List<SearchCandidate> candidates = [];

  await showModalBottomSheet(
    context: context,
    backgroundColor: MonotonTheme.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        Future<void> runSearch() async {
          final q = queryCtrl.text.trim();
          if (q.isEmpty) return;
          setSheetState(() {
            isSearching = true;
            statusMsg = isId ? 'Mencari "$q"...' : 'Searching "$q"...';
            candidates = [];
          });
          final res = await service.searchSongs(q);
          if (!ctx.mounted) return;
          setSheetState(() {
            isSearching = false;
            candidates = res;
            if (res.isEmpty) {
              statusMsg = isId
                  ? 'Tidak ada hasil langsung. Coba tekan "Unduh Cepat" di bawah.'
                  : 'No direct results. Try "Quick Download" below.';
            } else {
              statusMsg = '';
            }
          });
        }

        Future<void> handleDownloadStream(Stream<DownloadProgressEvent> stream) async {
          setSheetState(() {
            isDownloading = true;
            progress = 10;
            statusMsg = isId ? 'Menyiapkan unduhan...' : 'Preparing download...';
          });
          await for (final evt in stream) {
            if (!ctx.mounted) return;
            setSheetState(() {
              progress = evt.progress;
              statusMsg = evt.message;
            });
            if (evt.status == 'completed' && evt.track != null) {
              engine.addTrack(
                evt.track!,
                playImmediately: false,
                targetPlaylistId: targetPlaylistId,
              );
              setSheetState(() => isDownloading = false);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      targetPlaylistName != null
                          ? 'Berhasil diunduh & masuk ke "$targetPlaylistName": ${evt.track!.title}'
                          : 'Berhasil diunduh: ${evt.track!.title}',
                    ),
                    backgroundColor: MonotonTheme.cardLight,
                  ),
                );
              }
              Navigator.pop(ctx);
              return;
            }
            if (evt.status == 'not_found' || evt.status == 'error') {
              setSheetState(() => isDownloading = false);
              return;
            }
          }
          if (ctx.mounted) setSheetState(() => isDownloading = false);
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            14,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: MonotonTheme.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                targetPlaylistName != null
                    ? (isId ? 'Download ke "$targetPlaylistName"' : 'Download to "$targetPlaylistName"')
                    : (isId ? 'Cari & Download Musik' : 'Search & Download Music'),
                style: const TextStyle(
                  color: MonotonTheme.cream,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: queryCtrl,
                      autofocus: true,
                      style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: isId ? 'Judul lagu atau nama artis...' : 'Song title or artist...',
                        hintStyle: const TextStyle(color: MonotonTheme.textMuted),
                        filled: true,
                        fillColor: MonotonTheme.card,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: MonotonTheme.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: MonotonTheme.border),
                        ),
                      ),
                      onSubmitted: (_) => runSearch(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: (isSearching || isDownloading) ? null : runSearch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MonotonTheme.copper,
                      foregroundColor: MonotonTheme.obsidian,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Icon(Icons.search_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (isDownloading || isSearching || statusMsg.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: MonotonTheme.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: MonotonTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        statusMsg,
                        style: const TextStyle(color: MonotonTheme.textPrimary, fontSize: 12),
                      ),
                      if (isDownloading || isSearching) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: isSearching ? null : (progress / 100.0),
                            minHeight: 5,
                            backgroundColor: MonotonTheme.obsidian,
                            valueColor: const AlwaysStoppedAnimation<Color>(MonotonTheme.copper),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (candidates.isNotEmpty)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: candidates.length,
                    itemBuilder: (_, i) {
                      final c = candidates[i];
                      final mins = c.duration.inMinutes;
                      final secs = c.duration.inSeconds.remainder(60).toString().padLeft(2, '0');
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: MonotonTheme.cardLight,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: c.thumbnailUrl != null
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    c.thumbnailUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.music_note_rounded,
                                      color: MonotonTheme.copper,
                                    ),
                                  ),
                                )
                              : const Icon(Icons.music_note_rounded, color: MonotonTheme.copper),
                        ),
                        title: Text(
                          c.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MonotonTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        subtitle: Row(
                          children: [
                            if (c.isOfficial) ...[
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: MonotonTheme.copperGlow,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: MonotonTheme.copper.withAlpha(160), width: 0.7),
                                ),
                                child: const Text(
                                  'OFFICIAL',
                                  style: TextStyle(
                                    color: MonotonTheme.copperSoft,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ],
                            Flexible(
                              child: Text(
                                '${c.artist} · $mins:$secs · ${c.source.toUpperCase()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: MonotonTheme.textSecondary, fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.download_rounded, color: MonotonTheme.copper),
                          onPressed: isDownloading
                              ? null
                              : () => handleDownloadStream(service.downloadCandidate(c)),
                        ),
                        onTap: isDownloading
                            ? null
                            : () => handleDownloadStream(service.downloadCandidate(c)),
                      );
                    },
                  ),
                ),
              if (!isDownloading && queryCtrl.text.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        handleDownloadStream(service.downloadSong(queryCtrl.text.trim())),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: MonotonTheme.copperSoft,
                      side: const BorderSide(color: MonotonTheme.copper),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.bolt_rounded),
                    label: Text(
                      isId
                          ? 'Unduh Cepat Otomatis "${queryCtrl.text.trim()}"'
                          : 'Quick Auto-Download "${queryCtrl.text.trim()}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}
