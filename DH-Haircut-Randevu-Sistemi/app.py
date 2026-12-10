"""D&H HAİRCUT localhost randevu sistemi (yalnızca Python standart kütüphanesi)."""
from __future__ import annotations

import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import socket
import urllib.error
import urllib.request
from contextlib import contextmanager
from datetime import datetime, timezone
from http.cookies import SimpleCookie
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse
from uuid import uuid4

HOST, PORT = "127.0.0.1", int(os.environ.get("DH_PORT", "8000"))
ROOT = Path(__file__).resolve().parent
DB_PATH = ROOT / "dnhaircut.db"
ADMIN_USER = os.environ.get("DH_ADMIN_USER", "yonetici@dhhaircut.local")
ADMIN_PASSWORD = os.environ.get("DH_ADMIN_PASSWORD", "DHhaircut2026!")
OPENAI_KEY = os.environ.get("OPENAI_API_KEY", "")
TEXT_MODEL = os.environ.get("OPENAI_VISION_MODEL", "gpt-5.5")
IMAGE_MODEL = os.environ.get("OPENAI_IMAGE_MODEL", "gpt-image-2.5-sunburst")
SESSIONS: set[str] = set()

SERVICES = [
    {"id":"haircut", "name":"Saç Kesimi", "duration":30, "price":300, "description":"Makas veya makineyle kesim"},
    {"id":"fade", "name":"Fade Kesim", "duration":40, "price":400, "description":"Düşük, orta veya yüksek geçiş"},
    {"id":"beard", "name":"Sakal Tıraşı", "duration":20, "price":200, "description":"Sakal çizgisi ve şekillendirme"},
    {"id":"hair_beard", "name":"Saç + Sakal", "duration":50, "price":450, "description":"Saç kesimi ve sakal düzenleme"},
    {"id":"hair_beard_wash", "name":"Saç + Sakal + Yıkama", "duration":60, "price":600, "description":"Kesim, sakal ve saç yıkama"},
    {"id":"kids", "name":"Çocuk Tıraşı", "duration":30, "price":300, "description":"12 yaş ve altı için kesim"},
    {"id":"hot_towel", "name":"Sıcak Havlu Sakal Bakımı", "duration":30, "price":280, "description":"Sıcak havlu ve ustura ile bakım"},
]
SERVICES = {item["id"]: item for item in SERVICES}
ADDONS = {"wash_style":{"id":"wash_style","name":"Yıkama ve Fön","duration":20,"price":180,"description":"Yıkama ve günlük şekillendirme"},"brow":{"id":"brow","name":"Kaş Düzenleme","duration":15,"price":120,"description":"Doğal görünüme uygun kaş bakımı"},"skin_care":{"id":"skin_care","name":"Cilt Bakımı","duration":30,"price":350,"description":"Temel yüz temizliği ve bakım"}}
STAFF = {"murat":"Murat", "kaan":"Kaan", "serkan":"Serkan"}
VALID_STATUSES = {"pending", "approved", "cancelled", "completed"}
NAME_PATTERN = re.compile(r"[A-Za-zÇĞİÖŞÜçğıöşü]+(?:[ '-][A-Za-zÇĞİÖŞÜçğıöşü]+)*\Z")


@contextmanager
def connect_db():
    db = sqlite3.connect(DB_PATH, timeout=15)
    db.row_factory = sqlite3.Row
    try:
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def password_digest(password: str, salt: bytes) -> bytes:
    return hashlib.pbkdf2_hmac("sha256", password.encode("utf-8"), salt, 240_000)


def initialize_db() -> None:
    with connect_db() as db:
        db.execute("""CREATE TABLE IF NOT EXISTS appointments (
            id TEXT PRIMARY KEY, first_name TEXT NOT NULL DEFAULT '', last_name TEXT NOT NULL DEFAULT '',
            customer_name TEXT NOT NULL, phone TEXT NOT NULL DEFAULT '', service_id TEXT NOT NULL,
            service_name TEXT NOT NULL, price INTEGER NOT NULL, duration INTEGER NOT NULL,
            staff_id TEXT NOT NULL DEFAULT 'murat', staff_name TEXT NOT NULL DEFAULT 'Murat',
            notes TEXT NOT NULL DEFAULT '', start_at TEXT NOT NULL, start_epoch REAL NOT NULL,
            status TEXT NOT NULL CHECK(status IN ('pending','approved','cancelled','completed')),
            created_at TEXT NOT NULL
        )""")
        columns = {row["name"] for row in db.execute("PRAGMA table_info(appointments)")}
        migrations = {
            "first_name": "TEXT NOT NULL DEFAULT ''", "last_name": "TEXT NOT NULL DEFAULT ''",
            "phone": "TEXT NOT NULL DEFAULT ''", "staff_id": "TEXT NOT NULL DEFAULT 'murat'",
            "staff_name": "TEXT NOT NULL DEFAULT 'Murat'", "notes": "TEXT NOT NULL DEFAULT ''",
        }
        for column, definition in migrations.items():
            if column not in columns:
                db.execute(f"ALTER TABLE appointments ADD COLUMN {column} {definition}")
        db.execute("CREATE INDEX IF NOT EXISTS idx_appointments_start ON appointments(start_epoch)")
        db.execute("""CREATE TABLE IF NOT EXISTS managers (
            username TEXT PRIMARY KEY, salt TEXT NOT NULL, password_hash TEXT NOT NULL
        )""")
        if db.execute("SELECT 1 FROM managers LIMIT 1").fetchone() is None:
            salt = secrets.token_bytes(16)
            digest = password_digest(ADMIN_PASSWORD, salt)
            db.execute("INSERT INTO managers(username,salt,password_hash) VALUES(?,?,?)",
                       (ADMIN_USER, salt.hex(), digest.hex()))


def appointment_dict(row: sqlite3.Row) -> dict:
    return {
        "id":row["id"], "firstName":row["first_name"], "lastName":row["last_name"],
        "customerName":row["customer_name"], "phone":row["phone"],
        "serviceId":row["service_id"], "serviceName":row["service_name"],
        "price":row["price"], "duration":row["duration"], "staffId":row["staff_id"],
        "staffName":row["staff_name"], "notes":row["notes"],
        "start":row["start_at"], "status":row["status"],
    }


def clean_name(value: object, label: str) -> str:
    name = " ".join(str(value or "").strip().split())
    if not 2 <= len(name) <= 40 or not NAME_PATTERN.fullmatch(name):
        raise ValueError(f"{label}: 2-40 karakter, yalnızca harf, boşluk, kısa çizgi veya kesme işareti kullanın.")
    return name


def normalize_phone(value: object) -> str:
    raw = str(value or "").strip()
    if not re.fullmatch(r"05\d{2} ?\d{3} ?\d{2} ?\d{2}", raw):
        raise ValueError("Telefon numarasında yalnızca rakam ve doğru biçimde boşluk kullanın.")
    digits = re.sub(r"\D", "", raw)
    if len(digits) != 11 or not digits.startswith("05"):
        raise ValueError("Telefon 05XX XXX XX XX biçiminde, 11 rakam olmalı.")
    return f"{digits[:4]} {digits[4:7]} {digits[7:9]} {digits[9:11]}"


def open_slot(staff_id: str, start_epoch: float, duration: int, rows: list[sqlite3.Row]) -> bool:
    end = start_epoch + duration * 60
    return not any((row["staff_id"] == staff_id or staff_id == "any")
                   and row["start_epoch"] < end
                   and row["start_epoch"] + row["duration"] * 60 > start_epoch
                   for row in rows)


class RequestHandler(BaseHTTPRequestHandler):
    server_version = "DandHHaircut/1.0"

    def log_message(self, fmt: str, *args) -> None:
        print(f"[{self.log_date_time_string()}] {fmt % args}")

    def send_json(self, status: int, payload: dict, cookie: str | None = None) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        if cookie:
            self.send_header("Set-Cookie", cookie)
        self.end_headers()
        self.wfile.write(raw)

    def read_json(self, limit: int = 8_000_000) -> dict:
        size = int(self.headers.get("Content-Length", "0"))
        if size < 1 or size > limit:
            raise ValueError("İstek gövdesi boş veya izin verilen boyuttan büyük.")
        data = json.loads(self.rfile.read(size).decode("utf-8"))
        if not isinstance(data, dict):
            raise ValueError("JSON nesnesi bekleniyor.")
        return data

    def manager_session(self) -> bool:
        cookie = SimpleCookie()
        try:
            cookie.load(self.headers.get("Cookie", ""))
            token = cookie.get("dh_session")
            return bool(token and token.value in SESSIONS)
        except Exception:
            return False

    def api_error(self, exc: Exception) -> None:
        self.send_json(400, {"error": str(exc) or "İstek işlenemedi."})

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path == "/api/state":
            is_manager = self.manager_session()
            with connect_db() as db:
                rows = db.execute("SELECT * FROM appointments ORDER BY start_epoch").fetchall()
            appointments = [appointment_dict(r) for r in rows] if is_manager else []
            occupied = [{"start":r["start_at"], "duration":r["duration"], "staffId":r["staff_id"]}
                        for r in rows if r["status"] != "cancelled"]
            return self.send_json(200, {"services":list(SERVICES.values()), "addons":list(ADDONS.values()), "staff":[{"id":k,"name":v} for k,v in STAFF.items()], "appointments":appointments, "occupied":occupied, "manager":is_manager, "aiEnabled":bool(OPENAI_KEY)})
        if parsed.path == "/api/customer/appointments":
            try:
                phone = normalize_phone(parse_qs(parsed.query).get("phone", [""])[0])
                with connect_db() as db:
                    rows = db.execute("SELECT * FROM appointments WHERE phone=? ORDER BY start_epoch DESC", (phone,)).fetchall()
                return self.send_json(200, {"appointments":[appointment_dict(r) for r in rows]})
            except (ValueError, sqlite3.Error) as exc:
                return self.api_error(exc)
        if parsed.path in ("/", "/index.html"):
            body = (ROOT / "index.html").read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            return self.wfile.write(body)
        self.send_json(404, {"error":"Sayfa bulunamadı."})

    def do_POST(self) -> None:
        path = urlparse(self.path).path
        if path == "/api/admin/login":
            try:
                data = self.read_json(16_000)
                with connect_db() as db:
                    row = db.execute("SELECT * FROM managers WHERE username=?", (str(data.get("username", "")).strip(),)).fetchone()
                if not row:
                    return self.send_json(401, {"error":"Kullanıcı adı veya şifre hatalı."})
                expected = bytes.fromhex(row["password_hash"])
                actual = password_digest(str(data.get("password", "")), bytes.fromhex(row["salt"]))
                if not hmac.compare_digest(actual, expected):
                    return self.send_json(401, {"error":"Kullanıcı adı veya şifre hatalı."})
                token = secrets.token_urlsafe(32)
                SESSIONS.add(token)
                return self.send_json(200, {"ok":True}, f"dh_session={token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=28800")
            except (ValueError, TypeError, sqlite3.Error) as exc:
                return self.api_error(exc)
        if path == "/api/admin/logout":
            cookie = SimpleCookie()
            try:
                cookie.load(self.headers.get("Cookie", ""))
                token = cookie.get("dh_session")
                if token:
                    SESSIONS.discard(token.value)
            except Exception:
                pass
            return self.send_json(200, {"ok":True}, "dh_session=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0")
        if path == "/api/ai/recommend":
            return self.ai_recommendation()
        if path != "/api/appointments":
            return self.send_json(404, {"error":"Adres bulunamadı."})
        try:
            data = self.read_json(32_000)
            first = clean_name(data.get("firstName"), "Ad")
            last = clean_name(data.get("lastName"), "Soyad")
            phone = normalize_phone(data.get("phone"))
            service = SERVICES.get(str(data.get("serviceId", "")))
            if not service:
                return self.send_json(400, {"error":"Hizmet seçin."})
            addon_ids = data.get("addons", [])
            if not isinstance(addon_ids, list) or len(addon_ids) > len(ADDONS) or any(str(x) not in ADDONS for x in addon_ids) or len(set(map(str, addon_ids))) != len(addon_ids):
                return self.send_json(400, {"error":"Ek hizmet seçimi geçersiz."})
            addons = [ADDONS[str(x)] for x in addon_ids]
            total_price = service["price"] + sum(x["price"] for x in addons)
            total_duration = service["duration"] + sum(x["duration"] for x in addons)
            service_name = service["name"] + (" + " + " + ".join(x["name"] for x in addons) if addons else "")
            requested_staff = str(data.get("staffId", "any"))
            if requested_staff != "any" and requested_staff not in STAFF:
                return self.send_json(400, {"error":"Çalışan seçimi geçersiz."})
            start = datetime.fromisoformat(str(data.get("start", "")).replace("Z", "+00:00"))
            if start.tzinfo is None:
                start = start.astimezone()
            epoch = start.timestamp()
            if epoch <= datetime.now().timestamp():
                return self.send_json(400, {"error":"Geçmiş bir saate randevu alınamaz."})
            local_start = start.astimezone()
            if local_start.weekday() == 6 or local_start.hour < 9 or local_start.hour > 17 or (local_start.hour == 17 and local_start.minute > 30) or local_start.minute not in (0,30) or local_start.hour * 60 + local_start.minute + total_duration > 18 * 60:
                return self.send_json(400, {"error":"Seçilen saat çalışma saatleri dışında."})
            notes = " ".join(str(data.get("notes", "")).split())[:300]
            appointment_id = str(uuid4())
            chosen_staff = None
            with connect_db() as db:
                db.execute("BEGIN IMMEDIATE")
                existing = db.execute("SELECT staff_id,start_epoch,duration FROM appointments WHERE status!='cancelled'").fetchall()
                staff_ids = list(STAFF) if requested_staff == "any" else [requested_staff]
                for staff_id in staff_ids:
                    if open_slot(staff_id, epoch, total_duration, existing):
                        chosen_staff = staff_id
                        break
                if chosen_staff is None:
                    db.rollback()
                    return self.send_json(409, {"error":"Bu çalışan için saat dolu. Başka bir saat deneyin."})
                customer_name = f"{first} {last}"
                db.execute("""INSERT INTO appointments
                    (id,first_name,last_name,customer_name,phone,service_id,service_name,price,duration,staff_id,staff_name,notes,start_at,start_epoch,status,created_at)
                    VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)""",
                    (appointment_id,first,last,customer_name,phone,service["id"],service_name,total_price,total_duration,chosen_staff,STAFF[chosen_staff],notes,start.isoformat(),epoch,"pending",datetime.now(timezone.utc).isoformat()))
                row = db.execute("SELECT * FROM appointments WHERE id=?", (appointment_id,)).fetchone()
            return self.send_json(201, {"appointment":appointment_dict(row)})
        except (ValueError, TypeError, json.JSONDecodeError, sqlite3.Error) as exc:
            return self.api_error(exc)

    def ai_recommendation(self) -> None:
        if not OPENAI_KEY:
            return self.send_json(503, {"error":"AI için OPENAI_API_KEY ayarlayın. Kurulum adımları README.md dosyasında."})
        try:
            data = self.read_json(7_000_000)
            if data.get("consent") is not True:
                return self.send_json(400, {"error":"Fotoğrafı AI servisine göndermek için onay verin."})
            image_data = str(data.get("image", ""))
            match = re.fullmatch(r"data:(image/(?:jpeg|png|webp));base64,([A-Za-z0-9+/=]+)", image_data)
            if not match:
                return self.send_json(400, {"error":"JPG, PNG veya WEBP yüz fotoğrafı seçin."})
            mime, b64 = match.groups()
            raw = base64.b64decode(b64, validate=True)
            if len(raw) > 5_000_000:
                return self.send_json(413, {"error":"Fotoğraf en fazla 5 MB olabilir."})
            prompt = ("Fotoğraftaki kişinin kimliğini belirlemeye çalışma. Yalnızca saç çizgisi, saç yapısı ve görünen yüz oranlarına göre "
                "berberlik önerisi ver. Kişinin görünüşü veya karakteri hakkında yargı kurma. Türkçe, kısa cevap ver: yüz/saç şekline dair "
                "temkinli bir not ve üç uygulanabilir saç-sakal kesim önerisini, her biri için kısa gerekçeyle yaz. Sonra aynı kişinin kimliğini, "
                "tenini, ışığını ve arka planı mümkün olduğunca koruyarak önerilerden en uygun olanını gerçekçi bir berber sonrası görünüm olarak "
                "fotoğraf üzerinde düzenle. Yalnızca saç ve sakal biçimini değiştir; yeni kişi veya kolaj oluşturma. Sonuç görselinin bir stil "
                "simülasyonu olduğunu belirt. Bu bir güzellik/sağlık değerlendirmesi değildir.")
            payload = {
                "model":TEXT_MODEL,
                "input":[{"role":"user","content":[{"type":"input_text","text":prompt},{"type":"input_image","image_url":f"data:{mime};base64,{b64}","detail":"auto"}]}],
                "tools":[{"type":"image_generation","model":IMAGE_MODEL,"action":"edit","size":"1024x1024","quality":"low"}],
                "safety_identifier":"dh-haircut-local-user",
            }
            request = urllib.request.Request("https://api.openai.com/v1/responses", data=json.dumps(payload).encode("utf-8"), headers={"Authorization":f"Bearer {OPENAI_KEY}","Content-Type":"application/json"}, method="POST")
            try:
                with urllib.request.urlopen(request, timeout=240) as response:
                    result = json.loads(response.read())
            except urllib.error.HTTPError as exc:
                message = exc.read(1200).decode("utf-8", "replace")
                return self.send_json(502, {"error":f"AI servisi isteği reddetti ({exc.code}). {message[:300]}"})
            texts, images = [], []
            for item in result.get("output", []):
                if item.get("type") == "message":
                    for part in item.get("content", []):
                        if part.get("type") == "output_text":
                            texts.append(part.get("text", ""))
                if item.get("type") == "image_generation_call" and item.get("result"):
                    images.append(item["result"])
            if not images:
                return self.send_json(502, {"error":"AI metin önerisi döndürdü ancak görsel üretilemedi. Bir kez daha deneyin."})
            return self.send_json(200, {"recommendation":"\n".join(texts).strip(),"image":"data:image/png;base64,"+images[0]})
        except (ValueError, TypeError, json.JSONDecodeError) as exc:
            return self.api_error(exc)
        except (urllib.error.URLError, TimeoutError) as exc:
            return self.send_json(502, {"error":f"AI servisine bağlanılamadı: {exc}"})

    def do_PATCH(self) -> None:
        parts = urlparse(self.path).path.strip("/").split("/")
        if len(parts) != 4 or parts[0:2] != ["api", "appointments"] or parts[3] != "status":
            return self.send_json(404, {"error":"Adres bulunamadı."})
        appointment_id = parts[2]
        try:
            data = self.read_json(16_000)
            status = data.get("status")
            if status not in VALID_STATUSES:
                return self.send_json(400, {"error":"Geçersiz randevu durumu."})
            is_manager = self.manager_session()
            with connect_db() as db:
                row = db.execute("SELECT * FROM appointments WHERE id=?", (appointment_id,)).fetchone()
                if not row:
                    return self.send_json(404, {"error":"Randevu bulunamadı."})
                if not is_manager:
                    if status != "cancelled" or normalize_phone(data.get("phone")) != row["phone"]:
                        return self.send_json(403, {"error":"İptal için randevuda kullanılan telefon numarasını doğrulayın."})
                db.execute("UPDATE appointments SET status=? WHERE id=?", (status, appointment_id))
                updated = db.execute("SELECT * FROM appointments WHERE id=?", (appointment_id,)).fetchone()
            return self.send_json(200, {"appointment":appointment_dict(updated)})
        except (ValueError, TypeError, json.JSONDecodeError, sqlite3.Error) as exc:
            return self.api_error(exc)

    def do_OPTIONS(self) -> None:
        self.send_response(204)
        self.end_headers()


class LocalHTTPServer(ThreadingHTTPServer):
    allow_reuse_address = False

    def server_bind(self) -> None:
        if hasattr(socket, "SO_EXCLUSIVEADDRUSE"):
            self.socket.setsockopt(socket.SOL_SOCKET, socket.SO_EXCLUSIVEADDRUSE, 1)
        super().server_bind()


def main() -> None:
    initialize_db()
    server = None
    last_error = None
    candidates = [PORT] if "DH_PORT" in os.environ else range(PORT, PORT + 21)
    for candidate in candidates:
        try:
            server = LocalHTTPServer((HOST, candidate), RequestHandler)
            break
        except OSError as exc:
            last_error = exc
    if server is None:
        raise last_error or OSError("Yerel sunucu başlatılamadı.")
    actual_port = server.server_address[1]
    print("D&H HAİRCUT yerel randevu sistemi çalışıyor.")
    print(f"Tarayıcı adresi: http://{HOST}:{actual_port}")
    print(f"Veritabanı: {DB_PATH}")
    print(f"Yönetici kullanıcı adı: {ADMIN_USER}")
    print(f"Yönetici şifresi: {ADMIN_PASSWORD}")
    print("Sunucuyu durdurmak için Ctrl+C.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nSunucu kapatılıyor...")
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
