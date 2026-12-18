import base64
import json
import mimetypes
import os
import re
import sys
import threading
import time
import urllib.parse
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

try:
    import requests
except ImportError:
    requests = None

try:
    import yt_dlp
except ImportError:
    yt_dlp = None

try:
    from mutagen.id3 import ID3, APIC, TIT2, TPE1, TALB, error as ID3Error
    from mutagen.mp3 import MP3
except ImportError:
    ID3 = None
    MP3 = None


HOST = "127.0.0.1"
PORT = 8765
DOWNLOAD_DIR = Path(__file__).resolve().parent.parent / "downloads"
DOWNLOAD_DIR.mkdir(parents=True, exist_ok=True)
USER_MUSIC_DIR = Path.home() / "Music"

JOBS = {}
JOBS_LOCK = threading.Lock()


def sanitize_filename(name: str) -> str:
    cleaned = re.sub(r'[<>:"/\\|?*\x00-\x1f]', "", name).strip()
    return cleaned[:90] if cleaned else f"track_{int(time.time())}"


def fetch_itunes_metadata(query: str):
    if not requests:
        return None
    try:
        resp = requests.get(
            "https://itunes.apple.com/search",
            params={"term": query, "media": "music", "entity": "song", "limit": 1},
            timeout=8,
        )
        if resp.status_code == 200:
            results = resp.json().get("results", [])
            if results:
                item = results[0]
                art_url = item.get("artworkUrl100", "").replace("100x100bb", "600x600bb")
                return {
                    "title": item.get("trackName"),
                    "artist": item.get("artistName"),
                    "album": item.get("collectionName"),
                    "artwork_url": art_url,
                }
    except Exception as exc:
        print(f"[iTunes Lookup] Info: {exc}")
    return None


def download_image_bytes(url: str):
    if not url or not requests:
        return None, None
    try:
        r = requests.get(url, timeout=10)
        if r.status_code == 200 and r.content:
            ctype = r.headers.get("Content-Type", "image/jpeg").split(";")[0].strip()
            if not ctype.startswith("image/"):
                ctype = "image/jpeg"
            return r.content, ctype
    except Exception as exc:
        print(f"[Artwork Download] Warning: {exc}")
    return None, None


def embed_id3_metadata(mp3_path: Path, title: str, artist: str, album: str, art_bytes: bytes, art_mime: str):
    if not ID3 or not MP3:
        return
    try:
        audio = MP3(str(mp3_path))
        if audio.tags is None:
            audio.add_tags()
        audio.tags.delall("TIT2")
        audio.tags.delall("TPE1")
        audio.tags.delall("TALB")
        audio.tags.add(TIT2(encoding=3, text=title))
        audio.tags.add(TPE1(encoding=3, text=artist))
        audio.tags.add(TALB(encoding=3, text=album))
        if art_bytes:
            audio.tags.delall("APIC")
            audio.tags.add(
                APIC(
                    encoding=3,
                    mime=art_mime or "image/jpeg",
                    type=3,
                    desc="Cover",
                    data=art_bytes,
                )
            )
        audio.save(v2_version=3)
    except Exception as exc:
        print(f"[Mutagen Embed] Warning: {exc}")


def extract_id3_summary(mp3_path: Path):
    title = mp3_path.stem
    artist = "Unknown Artist"
    album = "Monoton Downloads"
    duration_sec = 0
    artwork_b64 = None

    if MP3:
        try:
            audio = MP3(str(mp3_path))
            if audio.info:
                duration_sec = int(audio.info.length)
            if audio.tags:
                if "TIT2" in audio.tags:
                    title = str(audio.tags["TIT2"].text[0])
                if "TPE1" in audio.tags:
                    artist = str(audio.tags["TPE1"].text[0])
                if "TALB" in audio.tags:
                    album = str(audio.tags["TALB"].text[0])
                for key in audio.tags.keys():
                    if key.startswith("APIC"):
                        apic = audio.tags[key]
                        if apic.data:
                            artwork_b64 = base64.b64encode(apic.data).decode("ascii")
                        break
        except Exception as exc:
            print(f"[Mutagen Read] Warning: {exc}")

    return {
        "id": mp3_path.name,
        "filename": mp3_path.name,
        "title": title,
        "artist": artist,
        "album": album,
        "duration_sec": duration_sec,
        "quality_badge": "MP3 320K",
        "stream_url": f"http://{HOST}:{PORT}/files/{urllib.parse.quote(mp3_path.name)}",
        "is_downloaded": mp3_path.parent == DOWNLOAD_DIR,
        "artwork_base64": artwork_b64,
    }


def run_download_job(job_id: str, query: str):
    def update_job(**kwargs):
        with JOBS_LOCK:
            JOBS[job_id].update(kwargs)

    if not yt_dlp:
        update_job(status="error", error="yt-dlp belum terinstal di Python.", progress=0)
        return

    update_job(status="searching", progress=12, message=f"Mencari: {query}")

    def progress_hook(d):
        if d.get("status") == "downloading":
            total = d.get("total_bytes") or d.get("total_bytes_estimate") or 0
            downloaded = d.get("downloaded_bytes") or 0
            if total > 0:
                pct = min(85, 20 + int((downloaded / total) * 65))
                update_job(status="downloading", progress=pct, message="Mengunduh audio...")
        elif d.get("status") == "finished":
            update_job(status="processing", progress=88, message="Menyematkan metadata & cover art...")

    ydl_opts = {
        "format": "bestaudio/best",
        "default_search": "ytsearch1",
        "noplaylist": True,
        "quiet": True,
        "no_warnings": True,
        "outtmpl": str(DOWNLOAD_DIR / "%(title)s.%(ext)s"),
        "progress_hooks": [progress_hook],
        "postprocessors": [
            {
                "key": "FFmpegExtractAudio",
                "preferredcodec": "mp3",
                "preferredquality": "320",
            }
        ],
    }

    try:
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(query, download=True)
            if "entries" in info:
                entries = [e for e in info["entries"] if e]
                if not entries:
                    update_job(status="not_found", progress=0, error="Lagu tidak ditemukan.")
                    return
                entry = entries[0]
            else:
                entry = info

            raw_title = entry.get("title") or query
            raw_artist = entry.get("artist") or entry.get("uploader") or "Monoton Agent"
            thumb_url = entry.get("thumbnail")

            prepared = Path(ydl.prepare_filename(entry))
            mp3_path = prepared.with_suffix(".mp3")
            if not mp3_path.exists():
                candidates = sorted(DOWNLOAD_DIR.glob("*.mp3"), key=lambda p: p.stat().st_mtime, reverse=True)
                if candidates:
                    mp3_path = candidates[0]
                elif prepared.exists():
                    mp3_path = prepared
                else:
                    update_job(status="not_found", progress=0, error="File hasil unduhan tidak ditemukan.")
                    return

            safe_name = sanitize_filename(raw_title) + mp3_path.suffix
            final_path = DOWNLOAD_DIR / safe_name
            if mp3_path != final_path:
                if final_path.exists():
                    final_path = DOWNLOAD_DIR / f"{sanitize_filename(raw_title)}_{int(time.time())}{mp3_path.suffix}"
                mp3_path.rename(final_path)
                mp3_path = final_path

            itunes = fetch_itunes_metadata(query)
            title = (itunes or {}).get("title") or raw_title
            artist = (itunes or {}).get("artist") or raw_artist
            album = (itunes or {}).get("album") or "Monoton Voice Download"
            art_url = (itunes or {}).get("artwork_url") or thumb_url

            art_bytes, art_mime = download_image_bytes(art_url)
            if mp3_path.suffix.lower() == ".mp3":
                embed_id3_metadata(mp3_path, title, artist, album, art_bytes, art_mime)

            track_data = extract_id3_summary(mp3_path)
            if not track_data.get("artwork_base64") and art_bytes:
                track_data["artwork_base64"] = base64.b64encode(art_bytes).decode("ascii")
            track_data["artwork_url"] = art_url

            update_job(
                status="completed",
                progress=100,
                message="Unduhan selesai!",
                track=track_data,
            )
    except Exception as exc:
        print(f"[Download Error] {exc}")
        update_job(status="error", progress=0, error=str(exc))


class MonotonHandler(BaseHTTPRequestHandler):
    def _send_cors_headers(self):
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Range")
        self.send_header("Access-Control-Expose-Headers", "Content-Range, Content-Length, Accept-Ranges")

    def _send_json(self, code: int, payload: dict):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self._send_cors_headers()
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        self.send_response(204)
        self._send_cors_headers()
        self.end_headers()

    def do_GET(self):
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        qs = urllib.parse.parse_qs(parsed.query)

        if path == "/api/health":
            self._send_json(
                200,
                {
                    "status": "ok",
                    "app": "Monoton Agent",
                    "yt_dlp": yt_dlp is not None,
                    "mutagen": MP3 is not None,
                    "download_dir": str(DOWNLOAD_DIR),
                },
            )
            return

        if path == "/api/tracks":
            tracks = []
            seen = set()
            scan_dirs = [DOWNLOAD_DIR]
            if USER_MUSIC_DIR.exists():
                scan_dirs.append(USER_MUSIC_DIR)
            for d in scan_dirs:
                for p in sorted(d.rglob("*.mp3"), key=lambda x: x.stat().st_mtime, reverse=True):
                    if p.name in seen:
                        continue
                    seen.add(p.name)
                    summary = extract_id3_summary(p)
                    if d != DOWNLOAD_DIR:
                        rel_music = p.relative_to(USER_MUSIC_DIR).as_posix()
                        summary["stream_url"] = f"http://{HOST}:{PORT}/music/{urllib.parse.quote(rel_music)}"
                    tracks.append(summary)
                    if len(tracks) >= 200:
                        break
            self._send_json(200, {"tracks": tracks})
            return

        if path == "/api/job":
            job_id = (qs.get("id") or [""])[0]
            with JOBS_LOCK:
                job = JOBS.get(job_id)
            if not job:
                self._send_json(404, {"error": "Job not found"})
            else:
                self._send_json(200, job)
            return

        if path.startswith("/music/"):
            rel = urllib.parse.unquote(path[len("/music/") :])
            target = (USER_MUSIC_DIR / rel).resolve()
            if not str(target).startswith(str(USER_MUSIC_DIR.resolve())) or not target.exists():
                self.send_error(404, "File not found")
                return
            mime, _ = mimetypes.guess_type(str(target))
            data = target.read_bytes()
            self.send_response(200)
            self._send_cors_headers()
            self.send_header("Content-Type", mime or "audio/mpeg")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Accept-Ranges", "bytes")
            self.end_headers()
            self.wfile.write(data)
            return

        if path.startswith("/files/"):
            rel = urllib.parse.unquote(path[len("/files/") :])
            target = (DOWNLOAD_DIR / rel).resolve()
            if not str(target).startswith(str(DOWNLOAD_DIR.resolve())) or not target.exists():
                self.send_error(404, "File not found")
                return
            mime, _ = mimetypes.guess_type(str(target))
            data = target.read_bytes()
            self.send_response(200)
            self._send_cors_headers()
            self.send_header("Content-Type", mime or "audio/mpeg")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Accept-Ranges", "bytes")
            self.end_headers()
            self.wfile.write(data)
            return

        self._send_json(404, {"error": "Unknown endpoint"})

    def do_POST(self):
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/api/download":
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length) if length > 0 else b"{}"
            try:
                body = json.loads(raw.decode("utf-8"))
            except Exception:
                body = {}
            query = (body.get("query") or "").strip()
            if not query:
                self._send_json(400, {"error": "Parameter 'query' wajib diisi."})
                return
            job_id = uuid.uuid4().hex[:12]
            with JOBS_LOCK:
                JOBS[job_id] = {
                    "id": job_id,
                    "query": query,
                    "status": "queued",
                    "progress": 5,
                    "message": "Memulai agen pengunduh...",
                }
            t = threading.Thread(target=run_download_job, args=(job_id, query), daemon=True)
            t.start()
            self._send_json(202, {"job_id": job_id, "status": "queued"})
            return

        self._send_json(404, {"error": "Unknown endpoint"})

    def log_message(self, format, *args):
        print(f"[Monoton Agent] {format % args}")


if __name__ == "__main__":
    print(f"========================================")
    print(f"  Monoton Music & Voice Agent Server")
    print(f"  Listening on http://{HOST}:{PORT}")
    print(f"  Downloads: {DOWNLOAD_DIR}")
    print(f"========================================")
    server = ThreadingHTTPServer((HOST, PORT), MonotonHandler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down Monoton Agent...")
        server.server_close()
