#!/usr/bin/env python3
"""JARVIS PC yardımcısı (AZRION Studios).

Telefondaki JARVIS'in bilgisayarına güvenli bağlanması için küçük bir program.
- Eşleştirme: ilk açılışta rastgele bir anahtar üretir, QR olarak gösterir.
- Bütün istekler AES-256-GCM ile şifrelidir; anahtar yalnızca bu bilgisayarda
  ve eşleştirdiğin telefonda durur.
- Yalnızca config.json içine SENİN yazdığın komutları ve uygulamaları çalıştırır.
  Rastgele komut kabul etmez.
- Telefonun gönderdiği dosyalar İndirilenler/JARVIS klasörüne kaydedilir.
- http://127.0.0.1:<port>/ adresinde (yalnızca bu bilgisayardan) telefondaki
  son konuşmayı görür, oradan JARVIS'e yazabilirsin.

Kurulum:  pip install cryptography qrcode psutil
Çalıştır: python jarvis_pc.py
Yeniden QR göster: python jarvis_pc.py --eslestir
Eşleştirmeyi iptal et (eski telefon bağlanamaz): python jarvis_pc.py --eslesmeyi-kaldir
"""

import base64
import html
import json
import os
import platform
import secrets
import shutil
import socket
import subprocess
import sys
import threading
import time
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs

try:
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
except ImportError:  # pragma: no cover
    print("Önce şunu çalıştır:  pip install cryptography qrcode psutil")
    sys.exit(1)

PROTOCOL = "jarvispc1"
AAD = PROTOCOL.encode()
MAX_BODY = 40 * 1024 * 1024
CLOCK_SKEW_MS = 2 * 60 * 1000


def config_dir() -> Path:
    if os.name == "nt":
        base = Path(os.environ.get("APPDATA", Path.home()))
        return base / "JarvisPC"
    return Path.home() / ".jarvis_pc"


CFG_DIR = config_dir()
KEY_FILE = CFG_DIR / "key.bin"
CFG_FILE = CFG_DIR / "config.json"

DEFAULT_CONFIG = {
    "port": 8765,
    "ad": platform.node() or "Bilgisayar",
    "komutlar": {
        "_ornek_derle": {"komut": "flutter build apk", "klasor": str(Path.home() / "projelerim" / "uygulama")}
    },
    "uygulamalar": {
        "_ornek_not_defteri": "notepad.exe" if os.name == "nt" else "gedit"
    },
}


def load_config() -> dict:
    CFG_DIR.mkdir(parents=True, exist_ok=True)
    if not CFG_FILE.exists():
        CFG_FILE.write_text(json.dumps(DEFAULT_CONFIG, ensure_ascii=False, indent=2), encoding="utf-8")
    cfg = json.loads(CFG_FILE.read_text(encoding="utf-8"))
    cfg.setdefault("port", 8765)
    cfg.setdefault("ad", platform.node() or "Bilgisayar")
    cfg.setdefault("komutlar", {})
    cfg.setdefault("uygulamalar", {})
    return cfg


def load_key(new: bool = False) -> bytes:
    CFG_DIR.mkdir(parents=True, exist_ok=True)
    if new or not KEY_FILE.exists():
        KEY_FILE.write_bytes(secrets.token_bytes(32))
        try:
            os.chmod(KEY_FILE, 0o600)
        except OSError:
            pass
    key = KEY_FILE.read_bytes()
    if len(key) != 32:
        raise SystemExit("Anahtar dosyası bozuk. --eslesmeyi-kaldir ile yeniden oluştur.")
    return key


def lan_ip() -> str:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))  # paket gönderilmez, yalnızca yerel adres seçilir
        return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        s.close()


def pairing_text(cfg: dict, key: bytes) -> str:
    k = base64.urlsafe_b64encode(key).decode().rstrip("=")
    name = str(cfg["ad"]).replace("|", " ")
    return f"{PROTOCOL}|{lan_ip()}|{cfg['port']}|{k}|{name}"


def show_pairing(cfg: dict, key: bytes) -> None:
    text = pairing_text(cfg, key)
    print("\nTelefonda: JARVIS > Cihazlar > Bilgisayarı eşleştir > QR oku\n")
    try:
        import qrcode

        qr = qrcode.QRCode(border=1)
        qr.add_data(text)
        qr.print_ascii(invert=True)
    except ImportError:
        print("(QR için: pip install qrcode)")
    print("QR okunmazsa bu satırı telefona elle gir (kimseyle paylaşma):")
    print(text + "\n")


# ------------------------------------------------------------------ şifreleme

def seal(key: bytes, obj: dict) -> bytes:
    nonce = secrets.token_bytes(12)
    c = AESGCM(key).encrypt(nonce, json.dumps(obj, ensure_ascii=False).encode(), AAD)
    return json.dumps({"v": 1, "n": base64.b64encode(nonce).decode(), "c": base64.b64encode(c).decode()}).encode()


def unseal(key: bytes, raw: bytes) -> dict:
    env = json.loads(raw)
    if env.get("v") != 1:
        raise ValueError("sürüm")
    p = AESGCM(key).decrypt(base64.b64decode(env["n"]), base64.b64decode(env["c"]), AAD)
    return json.loads(p)


# ------------------------------------------------------------------ durum

class State:
    def __init__(self, cfg: dict, key: bytes):
        self.cfg = cfg
        self.key = key
        self.seen = {}  # id -> zaman
        self.jobs = {}
        self.snapshot = None
        self.inbox = []
        self.lock = threading.Lock()

    def fresh(self, msg_id: str, t: int) -> bool:
        now = int(time.time() * 1000)
        if abs(now - int(t)) > CLOCK_SKEW_MS:
            return False
        with self.lock:
            for k in [k for k, v in self.seen.items() if now - v > 10 * 60 * 1000]:
                del self.seen[k]
            if msg_id in self.seen:
                return False
            self.seen[msg_id] = now
        return True


def status() -> dict:
    out = {"system": platform.system(), "name": platform.node()}
    try:
        total, used, free = shutil.disk_usage(Path.home())
        out["disk_free_gb"] = round(free / 1e9, 1)
    except OSError:
        pass
    try:
        import psutil

        out["cpu_percent"] = psutil.cpu_percent(interval=0.5)
        out["ram_percent"] = psutil.virtual_memory().percent
        out["uptime_hours"] = round((time.time() - psutil.boot_time()) / 3600, 1)
        bat = psutil.sensors_battery()
        if bat is not None:
            out["battery_percent"] = bat.percent
    except ImportError:
        pass
    return out


def safe_name(name: str) -> str:
    keep = "".join(ch for ch in name if ch.isalnum() or ch in "._- ()çğıöşüÇĞİÖŞÜ").strip(" .")
    return keep[:120] or "dosya"


def downloads_dir() -> Path:
    d = Path.home() / "Downloads" / "JARVIS"
    d.mkdir(parents=True, exist_ok=True)
    return d


def run_job(st: State, job_id: str, spec) -> None:
    if isinstance(spec, str):
        cmd, cwd = spec, None
    else:
        cmd, cwd = spec.get("komut", ""), spec.get("klasor")
    lines = []
    try:
        p = subprocess.Popen(cmd, shell=True, cwd=cwd or None, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                             text=True, encoding="utf-8", errors="replace")
        with st.lock:
            st.jobs[job_id]["pid"] = p.pid
        for line in p.stdout:
            lines.append(line.rstrip())
            if len(lines) > 400:
                lines = lines[-200:]
            with st.lock:
                st.jobs[job_id]["tail"] = lines[-40:]
        code = p.wait(timeout=30 * 60)
        with st.lock:
            st.jobs[job_id].update(done=True, code=code, tail=lines[-40:])
    except Exception as e:  # noqa: BLE001
        with st.lock:
            st.jobs[job_id].update(done=True, code=-1, tail=(lines + [f"Başlatılamadı: {e}"])[-40:])


def handle_op(st: State, op: str, args: dict):
    cfg = st.cfg
    if op == "ping":
        return {"name": cfg["ad"]}
    if op == "status":
        return status()
    if op == "commands":
        return {"komutlar": [k for k in cfg["komutlar"] if not k.startswith("_")],
                "uygulamalar": [k for k in cfg["uygulamalar"] if not k.startswith("_")]}
    if op == "run":
        name = str(args.get("name", ""))
        spec = cfg["komutlar"].get(name)
        if spec is None or name.startswith("_"):
            raise PermissionError(f'"{name}" izinli komutlar listesinde yok. config.json içine kendin eklemelisin.')
        job_id = uuid.uuid4().hex[:12]
        with st.lock:
            st.jobs[job_id] = {"name": name, "done": False, "tail": [], "start": time.time()}
        threading.Thread(target=run_job, args=(st, job_id, spec), daemon=True).start()
        return {"job": job_id}
    if op == "job":
        with st.lock:
            j = st.jobs.get(str(args.get("id", "")))
            if j is None:
                raise KeyError("Böyle bir iş yok.")
            return {"name": j["name"], "done": j["done"], "code": j.get("code"), "tail": j["tail"],
                    "seconds": round(time.time() - j["start"])}
    if op == "open":
        name = str(args.get("name", ""))
        target = cfg["uygulamalar"].get(name)
        if target is None or name.startswith("_"):
            raise PermissionError(f'"{name}" izinli uygulamalar listesinde yok.')
        if os.name == "nt":
            os.startfile(target)  # type: ignore[attr-defined]
        elif sys.platform == "darwin":
            subprocess.Popen(["open", target])
        else:
            subprocess.Popen([target], start_new_session=True)
        return {"opened": name}
    if op == "file_put":
        name = safe_name(str(args.get("name", "dosya")))
        data = base64.b64decode(args.get("data", ""))
        dest = downloads_dir() / name
        stem, suf, i = dest.stem, dest.suffix, 1
        while dest.exists():
            dest = dest.with_name(f"{stem} ({i}){suf}")
            i += 1
        dest.write_bytes(data)
        return {"saved": str(dest), "bytes": len(data)}
    if op == "handoff_put":
        with st.lock:
            st.snapshot = args.get("snapshot")
        return {"stored": True}
    if op == "inbox_get":
        with st.lock:
            msgs, st.inbox = st.inbox, []
        return {"messages": msgs}
    raise KeyError(f"Bilinmeyen işlem: {op}")


PAGE = """<!doctype html><html lang="tr"><meta charset="utf-8"><meta http-equiv="refresh" content="10">
<title>JARVIS · {name}</title><style>body{{font-family:sans-serif;max-width:760px;margin:24px auto;background:#0b1220;color:#dbe7ff}}
.t{{padding:8px 12px;border-radius:10px;margin:6px 0}}.u{{background:#1d2a44}}.a{{background:#13314a}}small{{color:#8aa}}
input{{width:80%;padding:10px}}button{{padding:10px}}</style>
<h2>JARVIS · kaldığın yer</h2><small>{when}</small>{turns}{tasks}
<form method="post" action="/mesaj"><input name="m" placeholder="JARVIS'e yaz (telefonda işlenir)" autofocus>
<button>Gönder</button></form><small>Bu sayfa yalnızca bu bilgisayardan açılır. Telefon uygulaması açıkken mesajı birkaç saniye içinde alır.</small></html>"""


def render_page(st: State) -> bytes:
    with st.lock:
        snap = st.snapshot or {}
        pending = len(st.inbox)
    turns = "".join(
        f'<div class="t {"u" if t.get("role") == "user" else "a"}">{html.escape(str(t.get("text", "")))}</div>'
        for t in snap.get("turns", []))
    tasks = ""
    if snap.get("tasks"):
        tasks = "<h3>Açık işler</h3><ul>" + "".join(f"<li>{html.escape(str(x))}</li>" for x in snap["tasks"]) + "</ul>"
    when = f"Telefonun son gönderimi: {html.escape(str(snap.get('at', 'henüz yok')))}"
    if pending:
        when += f" · telefona gitmeyi bekleyen mesaj: {pending}"
    return PAGE.format(name=html.escape(st.cfg["ad"]), when=when, turns=turns or "<p>Henüz konuşma gelmedi.</p>",
                       tasks=tasks).encode()


def make_handler(st: State):
    class H(BaseHTTPRequestHandler):
        server_version = "JarvisPC/1"

        def log_message(self, fmt, *a):  # içerik yazılmaz
            pass

        def _local(self) -> bool:
            return self.client_address[0] in ("127.0.0.1", "::1")

        def _send(self, code: int, body: bytes, ctype="application/json"):
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path == "/" and self._local():
                return self._send(200, render_page(st), "text/html; charset=utf-8")
            self._send(404, b'{"error":"yok"}')

        def do_POST(self):
            n = int(self.headers.get("Content-Length", "0") or 0)
            if n <= 0 or n > MAX_BODY:
                return self._send(413, b'{"error":"boyut"}')
            raw = self.rfile.read(n)
            if self.path == "/mesaj":
                if not self._local():
                    return self._send(403, b'{"error":"yalnizca bu bilgisayar"}')
                m = parse_qs(raw.decode("utf-8", "replace")).get("m", [""])[0].strip()
                if m:
                    with st.lock:
                        st.inbox.append({"text": m[:2000], "at": int(time.time() * 1000)})
                self.send_response(303)
                self.send_header("Location", "/")
                self.end_headers()
                return
            if self.path != "/api":
                return self._send(404, b'{"error":"yok"}')
            try:
                req = unseal(st.key, raw)
            except Exception:  # noqa: BLE001
                return self._send(401, b'{"error":"sifre dogrulanamadi"}')
            msg_id = str(req.get("id", ""))
            if not msg_id or not st.fresh(msg_id, req.get("t", 0)):
                return self._send(401, b'{"error":"eski ya da tekrar eden istek"}')
            op = str(req.get("op", ""))
            try:
                result = handle_op(st, op, req.get("args") or {})
                out = {"ok": True, "result": result}
            except Exception as e:  # noqa: BLE001
                out = {"ok": False, "error": str(e)}
            out.update(re=msg_id, t=int(time.time() * 1000))
            print(f"[{time.strftime('%H:%M:%S')}] {op} {'tamam' if out['ok'] else 'hata'}")
            self._send(200, seal(st.key, out))

    return H


def main() -> None:
    args = sys.argv[1:]
    cfg = load_config()
    key = load_key(new="--eslesmeyi-kaldir" in args)
    if "--eslesmeyi-kaldir" in args:
        print("Eski eşleştirme iptal edildi; eski telefon artık bağlanamaz. Yeni QR:")
    if "--eslestir" in args or "--eslesmeyi-kaldir" in args or not (CFG_DIR / ".gosterildi").exists():
        show_pairing(cfg, key)
        (CFG_DIR / ".gosterildi").write_text("1")
    st = State(cfg, key)
    srv = ThreadingHTTPServer(("0.0.0.0", int(cfg["port"])), make_handler(st))
    print(f"JARVIS PC yardımcısı çalışıyor: {lan_ip()}:{cfg['port']}  (ayarlar: {CFG_FILE})")
    print(f"Kaldığın yer sayfası: http://127.0.0.1:{cfg['port']}/   Kapatmak için Ctrl+C")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
