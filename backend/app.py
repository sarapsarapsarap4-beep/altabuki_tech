import os, sqlite3, datetime, secrets
from functools import wraps
from flask import Flask, request, jsonify, g
from flask_cors import CORS
from werkzeug.security import generate_password_hash, check_password_hash
import jwt

APP_DIR = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.environ.get("BAQSHAT_DB", os.path.join(APP_DIR, "baqshat.db"))
SECRET = os.environ.get("BAQSHAT_SECRET")
if not SECRET:
    SECRET = secrets.token_urlsafe(48)
    print("WARNING: BAQSHAT_SECRET is temporary. Set a persistent secret before deployment.")

app = Flask(__name__)
CORS(app, resources={r"/api/*": {"origins": os.environ.get("CORS_ORIGINS", "*")}})
app.config["MAX_CONTENT_LENGTH"] = 8 * 1024 * 1024

SCHEMA = """
PRAGMA foreign_keys=ON;
CREATE TABLE IF NOT EXISTS users(
 id INTEGER PRIMARY KEY AUTOINCREMENT, first_name TEXT NOT NULL, last_name TEXT NOT NULL,
 phone TEXT NOT NULL UNIQUE, email TEXT, password_hash TEXT NOT NULL,
 role TEXT NOT NULL DEFAULT 'customer', status TEXT NOT NULL DEFAULT 'active',
 created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS wallets(
 id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL UNIQUE REFERENCES users(id),
 balance INTEGER NOT NULL DEFAULT 0 CHECK(balance >= 0)
);
CREATE TABLE IF NOT EXISTS wallet_ledger(
 id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL REFERENCES users(id),
 amount INTEGER NOT NULL, entry_type TEXT NOT NULL, status TEXT NOT NULL,
 reference TEXT NOT NULL UNIQUE, description TEXT, created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS networks(
 id INTEGER PRIMARY KEY AUTOINCREMENT, owner_id INTEGER NOT NULL REFERENCES users(id),
 name TEXT NOT NULL, description TEXT, governorate TEXT, city TEXT, contact_phone TEXT,
 status TEXT NOT NULL DEFAULT 'pending', created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS network_requests(
 id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL REFERENCES users(id),
 name TEXT NOT NULL, description TEXT, governorate TEXT, city TEXT, contact_phone TEXT,
 status TEXT NOT NULL DEFAULT 'pending', admin_note TEXT, created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS categories(
 id INTEGER PRIMARY KEY AUTOINCREMENT, network_id INTEGER NOT NULL REFERENCES networks(id),
 name TEXT NOT NULL, description TEXT, active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS packages(
 id INTEGER PRIMARY KEY AUTOINCREMENT, network_id INTEGER NOT NULL REFERENCES networks(id),
 category_id INTEGER REFERENCES categories(id), name TEXT NOT NULL, price INTEGER NOT NULL,
 data_volume TEXT, duration TEXT, active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS cards(
 id INTEGER PRIMARY KEY AUTOINCREMENT, network_id INTEGER NOT NULL REFERENCES networks(id),
 package_id INTEGER REFERENCES packages(id), username TEXT NOT NULL, password TEXT NOT NULL,
 serial TEXT UNIQUE, price INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'available',
 sold_to INTEGER REFERENCES users(id), sold_at TEXT
);
CREATE TABLE IF NOT EXISTS purchases(
 id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL REFERENCES users(id),
 network_id INTEGER NOT NULL REFERENCES networks(id), card_id INTEGER NOT NULL UNIQUE REFERENCES cards(id),
 amount INTEGER NOT NULL, status TEXT NOT NULL, created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS payment_methods(
 id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, account_number TEXT,
 account_holder TEXT, instructions TEXT, active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE IF NOT EXISTS deposits(
 id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL REFERENCES users(id),
 amount INTEGER NOT NULL, payment_method_id INTEGER REFERENCES payment_methods(id),
 receipt_path TEXT, status TEXT NOT NULL DEFAULT 'pending', created_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS commission_settings(
 id INTEGER PRIMARY KEY CHECK(id=1), platform_percent REAL NOT NULL DEFAULT 10
);
CREATE TABLE IF NOT EXISTS audit_logs(
 id INTEGER PRIMARY KEY AUTOINCREMENT, actor_id INTEGER, action TEXT NOT NULL,
 target_type TEXT, target_id INTEGER, created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_network_status ON networks(status);
CREATE INDEX IF NOT EXISTS idx_cards_status ON cards(status);
CREATE INDEX IF NOT EXISTS idx_ledger_user ON wallet_ledger(user_id, created_at);
CREATE INDEX IF NOT EXISTS idx_requests_status ON network_requests(status);
"""

def db():
    if "db" not in g:
        g.db = sqlite3.connect(DB_PATH)
        g.db.row_factory = sqlite3.Row
        g.db.execute("PRAGMA foreign_keys=ON")
    return g.db

@app.teardown_appcontext
def close_db(_):
    conn = g.pop("db", None)
    if conn is not None: conn.close()

def init_db():
    with sqlite3.connect(DB_PATH) as conn:
        conn.executescript(SCHEMA)
        conn.execute("INSERT OR IGNORE INTO commission_settings(id, platform_percent) VALUES(1,10)")
        conn.commit()

def now():
    return datetime.datetime.now(datetime.timezone.utc).isoformat()

def fail(message, code=400):
    return jsonify(success=False, message=message), code

def current_user():
    header = request.headers.get("Authorization", "")
    if not header.startswith("Bearer "): return None
    try:
        payload = jwt.decode(header[7:], SECRET, algorithms=["HS256"])
        return db().execute("SELECT * FROM users WHERE id=? AND status='active'", (payload["sub"],)).fetchone()
    except Exception:
        return None

def auth(required_role=None):
    def deco(fn):
        @wraps(fn)
        def wrapper(*args, **kwargs):
            user = current_user()
            if not user: return fail("يلزم تسجيل الدخول", 401)
            if required_role and user["role"] not in required_role:
                return fail("ليست لديك صلاحية لتنفيذ هذا الإجراء", 403)
            g.user = user
            return fn(*args, **kwargs)
        return wrapper
    return deco

def token_for(user_id):
    return jwt.encode({"sub": user_id, "iat": datetime.datetime.now(datetime.timezone.utc),
                       "exp": datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(days=14)}, SECRET, algorithm="HS256")

def profile(user):
    return {"id": user["id"], "first_name": user["first_name"], "last_name": user["last_name"],
            "phone": user["phone"], "email": user["email"], "role": user["role"]}

@app.get("/")
def home():
    return jsonify(message="Server is running", server="Baqshat Tech", status="online")

@app.get("/api/status")
def status():
    return jsonify(success=True, server="Baqshat Tech", status="online")

@app.post("/api/auth/register")
def register():
    data = request.get_json(silent=True) or {}
    first, last = str(data.get("first_name","")).strip(), str(data.get("last_name","")).strip()
    phone, password = str(data.get("phone","")).strip(), str(data.get("password",""))
    if not first or not last or len(phone) < 7 or len(password) < 8:
        return fail("أدخل الاسم ورقم هاتف صحيحاً وكلمة مرور من 8 أحرف على الأقل")
    conn = db()
    try:
        cur = conn.execute("INSERT INTO users(first_name,last_name,phone,email,password_hash,role,created_at) VALUES(?,?,?,?,?,'customer',?)",
            (first,last,phone,data.get("email"),generate_password_hash(password),now()))
        uid = cur.lastrowid
        conn.execute("INSERT INTO wallets(user_id,balance) VALUES(?,0)", (uid,))
        conn.commit()
    except sqlite3.IntegrityError:
        conn.rollback(); return fail("رقم الهاتف مسجل مسبقاً",409)
    user = conn.execute("SELECT * FROM users WHERE id=?", (uid,)).fetchone()
    return jsonify(success=True, token=token_for(uid), user=profile(user)), 201

@app.post("/api/auth/login")
def login():
    data = request.get_json(silent=True) or {}
    user = db().execute("SELECT * FROM users WHERE phone=?", (str(data.get("phone","")).strip(),)).fetchone()
    if not user or not check_password_hash(user["password_hash"], str(data.get("password",""))):
        return fail("رقم الهاتف أو كلمة المرور غير صحيحة",401)
    if user["status"] != "active": return fail("الحساب غير نشط",403)
    return jsonify(success=True, token=token_for(user["id"]), user=profile(user))

@app.get("/api/me")
@auth()
def me(): return jsonify(success=True, user=profile(g.user))

@app.get("/api/networks")
def networks():
    rows = db().execute("SELECT id,name,description,governorate,city,contact_phone FROM networks WHERE status='approved' ORDER BY name").fetchall()
    return jsonify(success=True, networks=[dict(r) for r in rows])

@app.post("/api/network-requests")
@auth()
def network_request():
    data = request.get_json(silent=True) or {}
    name, phone = str(data.get("name","")).strip(), str(data.get("contact_phone","")).strip()
    if not name or not phone: return fail("اسم الشبكة ورقم التواصل مطلوبان")
    conn = db()
    existing = conn.execute("SELECT id FROM network_requests WHERE user_id=? AND status='pending'", (g.user["id"],)).fetchone()
    if existing: return fail("لديك طلب شبكة قيد المراجعة بالفعل",409)
    conn.execute("INSERT INTO network_requests(user_id,name,description,governorate,city,contact_phone,created_at) VALUES(?,?,?,?,?,?,?)",
        (g.user["id"],name,data.get("description"),data.get("governorate"),data.get("city"),phone,now()))
    conn.commit()
    return jsonify(success=True,message="تم إرسال الطلب للمراجعة"),201

@app.get("/api/wallet")
@auth()
def wallet():
    row = db().execute("SELECT balance FROM wallets WHERE user_id=?", (g.user["id"],)).fetchone()
    return jsonify(success=True,balance=row["balance"] if row else 0,currency="YER")

@app.get("/api/wallet/transactions")
@auth()
def wallet_transactions():
    rows = db().execute("SELECT amount,entry_type,status,reference,description,created_at FROM wallet_ledger WHERE user_id=? ORDER BY id DESC LIMIT 100",(g.user["id"],)).fetchall()
    return jsonify(success=True,transactions=[dict(r) for r in rows])

@app.get("/api/purchases")
@auth()
def purchases():
    rows = db().execute("SELECT p.id,p.amount,p.status,p.created_at,n.name network_name FROM purchases p JOIN networks n ON n.id=p.network_id WHERE p.user_id=? ORDER BY p.id DESC",(g.user["id"],)).fetchall()
    return jsonify(success=True,purchases=[dict(r) for r in rows])

@app.get("/api/admin/network-requests")
@auth(["admin"])
def admin_requests():
    rows = db().execute("SELECT r.*,u.phone user_phone FROM network_requests r JOIN users u ON u.id=r.user_id ORDER BY r.id DESC").fetchall()
    return jsonify(success=True,requests=[dict(r) for r in rows])

@app.post("/api/admin/network-requests/<int:req_id>/decision")
@auth(["admin"])
def decide_request(req_id):
    data = request.get_json(silent=True) or {}
    decision = data.get("decision")
    if decision not in ("approved","rejected"): return fail("قرار غير صالح")
    conn = db()
    req = conn.execute("SELECT * FROM network_requests WHERE id=?", (req_id,)).fetchone()
    if not req or req["status"] != "pending": return fail("الطلب غير موجود أو تمت معالجته",404)
    try:
        conn.execute("UPDATE network_requests SET status=?,admin_note=? WHERE id=?", (decision,data.get("note"),req_id))
        if decision == "approved":
            conn.execute("INSERT INTO networks(owner_id,name,description,governorate,city,contact_phone,status,created_at) VALUES(?,?,?,?,?,?,'approved',?)",
                (req["user_id"],req["name"],req["description"],req["governorate"],req["city"],req["contact_phone"],now()))
            conn.execute("UPDATE users SET role='network_owner' WHERE id=?", (req["user_id"],))
        conn.execute("INSERT INTO audit_logs(actor_id,action,target_type,target_id,created_at) VALUES(?,?,?,?,?)",
            (g.user["id"],"network_request_"+decision,"network_request",req_id,now()))
        conn.commit()
    except Exception:
        conn.rollback(); return fail("تعذر معالجة الطلب")
    return jsonify(success=True,message="تم حفظ القرار")

@app.get("/api/owner/networks")
@auth(["network_owner","admin"])
def owner_networks():
    if g.user["role"] == "admin":
        rows = db().execute("SELECT * FROM networks ORDER BY id DESC").fetchall()
    else:
        rows = db().execute("SELECT * FROM networks WHERE owner_id=? ORDER BY id DESC",(g.user["id"],)).fetchall()
    return jsonify(success=True,networks=[dict(r) for r in rows])

@app.get("/api/admin/dashboard")
@auth(["admin"])
def admin_dashboard():
    conn = db()
    return jsonify(success=True,
        users=conn.execute("SELECT COUNT(*) c FROM users").fetchone()["c"],
        networks=conn.execute("SELECT COUNT(*) c FROM networks").fetchone()["c"],
        pending_requests=conn.execute("SELECT COUNT(*) c FROM network_requests WHERE status='pending'").fetchone()["c"],
        purchases=conn.execute("SELECT COUNT(*) c FROM purchases").fetchone()["c"])

@app.errorhandler(413)
def too_large(_): return fail("حجم الملف أكبر من المسموح",413)

init_db()

if __name__ == "__main__":
    app.run(host=os.environ.get("HOST","0.0.0.0"), port=int(os.environ.get("PORT","5000")))
