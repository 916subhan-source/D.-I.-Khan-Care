"""
FastAPI Application Entry Point for D.I. Khan Doctor Appointment System.
"""

from contextlib import asynccontextmanager
from fastapi import FastAPI, Response
from fastapi.staticfiles import StaticFiles
from fastapi.middleware.cors import CORSMiddleware
from fastapi.middleware.gzip import GZipMiddleware
from app.core.config import settings
from app.core.database import engine, Base
from app.core.redis import redis_manager
from app.routers import auth, doctors, booking, assistants, doctor_portal, admin

@asynccontextmanager
async def lifespan(app: FastAPI):
    # Startup: Connect to Redis & Create database tables if not existing
    await redis_manager.connect()
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        # Database schema synchronization for SQLite and PostgreSQL
        from sqlalchemy import text
        for col_name, col_type in [
            ("patient_name", "VARCHAR(120)"),
            ("patient_phone", "VARCHAR(30)"),
            ("patient_email", "VARCHAR(255)")
        ]:
            try:
                if "sqlite" in settings.DATABASE_URL:
                    await conn.execute(text(f"ALTER TABLE appointments ADD COLUMN {col_name} {col_type}"))
                else:
                    await conn.execute(text(f"ALTER TABLE appointments ADD COLUMN IF NOT EXISTS {col_name} {col_type}"))
            except Exception:
                pass

        for col_name, col_type, default_val in [
            ("profile_image", "VARCHAR(500)", None),
            ("morning_start", "VARCHAR(10)", "'09:00'"),
            ("morning_end", "VARCHAR(10)", "'13:00'"),
            ("evening_start", "VARCHAR(10)", "'17:00'"),
            ("evening_end", "VARCHAR(10)", "'21:00'")
        ]:
            try:
                default_clause = f" DEFAULT {default_val}" if default_val else ""
                if "sqlite" in settings.DATABASE_URL:
                    await conn.execute(text(f"ALTER TABLE doctors ADD COLUMN {col_name} {col_type}{default_clause}"))
                else:
                    await conn.execute(text(f"ALTER TABLE doctors ADD COLUMN IF NOT EXISTS {col_name} {col_type}{default_clause}"))
            except Exception:
                pass

        # Bug fix: ensure amount_paid column exists on payments table (added for PARTIAL payment tracking)
        try:
            if "sqlite" in settings.DATABASE_URL:
                await conn.execute(text("ALTER TABLE payments ADD COLUMN amount_paid NUMERIC(10,2) DEFAULT 0.00"))
            else:
                await conn.execute(text("ALTER TABLE payments ADD COLUMN IF NOT EXISTS amount_paid NUMERIC(10,2) DEFAULT 0.00"))
        except Exception:
            pass  # Column already exists — safe to ignore

        # Loyalty VIP Card, Special Day, and Media Gallery schema migrations
        loyalty_cols_doc = [
            ("loyalty_card_enabled", "BOOLEAN DEFAULT FALSE"),
            ("loyalty_card_title", "VARCHAR(120) DEFAULT 'VIP Loyalty Card'"),
            ("loyalty_card_image_url", "VARCHAR(500)"),
            ("loyalty_discount_percent", "NUMERIC(5,2) DEFAULT 10.00"),
            ("custom_special_day", "VARCHAR(20) DEFAULT 'sunday'"),
            ("gallery_media", "TEXT DEFAULT '[]'")
        ]
        for col_name, col_def in loyalty_cols_doc:
            try:
                if "sqlite" in settings.DATABASE_URL:
                    await conn.execute(text(f"ALTER TABLE doctors ADD COLUMN {col_name} {col_def}"))
                else:
                    await conn.execute(text(f"ALTER TABLE doctors ADD COLUMN IF NOT EXISTS {col_name} {col_def}"))
            except Exception:
                pass

        loyalty_cols_appt = [
            ("has_loyalty_discount", "BOOLEAN DEFAULT FALSE"),
            ("loyalty_discount_amount", "NUMERIC(10,2) DEFAULT 0.00"),
            ("loyalty_applicant_name", "VARCHAR(120)"),
            ("loyalty_guardian_name", "VARCHAR(120)"),
            ("loyalty_dob", "VARCHAR(30)"),
            ("loyalty_gender", "VARCHAR(20)"),
            ("loyalty_cnic", "VARCHAR(30)"),
            ("loyalty_mobile", "VARCHAR(30)"),
            ("loyalty_whatsapp", "VARCHAR(30)"),
            ("loyalty_email", "VARCHAR(255)"),
            ("loyalty_address", "TEXT"),
            ("loyalty_city", "VARCHAR(80) DEFAULT 'Dera Ismail Khan'")
        ]
        for col_name, col_def in loyalty_cols_appt:
            try:
                if "sqlite" in settings.DATABASE_URL:
                    await conn.execute(text(f"ALTER TABLE appointments ADD COLUMN {col_name} {col_def}"))
                else:
                    await conn.execute(text(f"ALTER TABLE appointments ADD COLUMN IF NOT EXISTS {col_name} {col_def}"))
            except Exception:
                pass

        loyalty_cols_pay = [
            ("original_amount", "NUMERIC(10,2) DEFAULT 0.00"),
            ("discount_amount", "NUMERIC(10,2) DEFAULT 0.00")
        ]
        for col_name, col_def in loyalty_cols_pay:
            try:
                if "sqlite" in settings.DATABASE_URL:
                    await conn.execute(text(f"ALTER TABLE payments ADD COLUMN {col_name} {col_def}"))
                else:
                    await conn.execute(text(f"ALTER TABLE payments ADD COLUMN IF NOT EXISTS {col_name} {col_def}"))
            except Exception:
                pass

        # Performance optimization: composite indexes for instant doctor portal queries
        try:
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_doctor_slots_lookup ON doctor_slots (doctor_id, status, start_time)"))
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_doctor_slots_doctor_start ON doctor_slots (doctor_id, start_time)"))
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_appointments_doctor_created ON appointments (doctor_id, created_at DESC)"))
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_appointments_doctor_status ON appointments (doctor_id, status)"))
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_appointments_patient_phone ON appointments (patient_phone)"))
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_appointments_slip_status ON appointments (slip_number, status)"))
            await conn.execute(text("CREATE INDEX IF NOT EXISTS ix_payments_appointment_status ON payments (appointment_id, status)"))
        except Exception:
            pass

        try:
            await conn.execute(text("UPDATE appointments SET patient_name = (SELECT full_name FROM users WHERE users.id = appointments.patient_id) WHERE patient_name IS NULL"))
            await conn.execute(text("UPDATE appointments SET patient_phone = (SELECT phone FROM users WHERE users.id = appointments.patient_id) WHERE patient_phone IS NULL"))
            await conn.execute(text("UPDATE appointments SET patient_email = (SELECT email FROM users WHERE users.id = appointments.patient_id) WHERE patient_email IS NULL"))
            await conn.execute(text("UPDATE doctors SET morning_start = '09:00' WHERE morning_start IS NULL"))
            await conn.execute(text("UPDATE doctors SET morning_end = '13:00' WHERE morning_end IS NULL"))
            await conn.execute(text("UPDATE doctors SET evening_start = '17:00' WHERE evening_start IS NULL"))
            await conn.execute(text("UPDATE doctors SET evening_end = '21:00' WHERE evening_end IS NULL"))

            # Ensure verified Google Maps URLs for clinics opposite DHQ hospital if empty
            await conn.execute(text("""
                UPDATE doctors 
                SET google_maps_url = 'https://www.google.com/maps/search/?api=1&query=Al-Shifa+Hospital+Opposite+DHQ+Hospital+Dera+Ismail+Khan'
                WHERE (google_maps_url IS NULL OR TRIM(google_maps_url) = '')
                  AND (clinic_address LIKE '%Ali Hospital%' OR clinic_address LIKE '%Al-Shifa%' OR id = '52f87cb0-8e54-4d87-8acd-a9ab4d5e1282')
            """))
            await conn.execute(text("""
                UPDATE doctors 
                SET google_maps_url = 'https://www.google.com/maps/search/?api=1&query=RK+Surgical+%26+Aesthetic+Clinic+Jinnah+2+Opposite+DHQ+Hospital+Dera+Ismail+Khan'
                WHERE (google_maps_url IS NULL OR TRIM(google_maps_url) = '')
                  AND (clinic_address LIKE '%RK%' OR id IN ('e3858a27-da7d-4d13-a4d4-9c6f1ffe7c71', 'a22da1cd-e4c8-48bf-93d6-8c05789fdd4d'))
            """))

            # Ensure production Admin credentials match user configuration
            from app.core.security import get_password_hash
            new_admin_email = "ncpa.cpl@yahoomail.com"
            new_admin_pw = "ABC1122abc098"
            new_admin_hash = get_password_hash(new_admin_pw)
            await conn.execute(
                text("UPDATE users SET email = :email, password_hash = :hash, plain_password = :plain WHERE role = 'ADMIN'"),
                {"email": new_admin_email, "hash": new_admin_hash, "plain": new_admin_pw}
            )
            await conn.execute(
                text("""
                    UPDATE doctors
                    SET specialty = 'Medical Specialist'
                    WHERE id = '6e382e2b-0e3b-46e4-a4d1-5a9d78313fc9'
                      AND LOWER(TRIM(specialty)) = 'general physician'
                """)
            )
        except Exception:
            pass
    # Startup: Launch periodic 1-hour appointment reminder background runner
    # NOTE: Only runs in non-serverless environments (Vercel serverless doesn't support long-running tasks)
    import asyncio
    import os
    from app.core.database import AsyncSessionLocal
    from app.services.notification_service import notification_service

    reminder_task = None
    is_serverless = os.getenv("VERCEL", "") or os.getenv("AWS_LAMBDA_FUNCTION_NAME", "")

    if not is_serverless:
        async def periodic_1h_reminder_loop():
            """Periodically checks and sends 1-hour reminder notifications."""
            while True:
                try:
                    await asyncio.sleep(60) # Initial 1m delay, then runs every 3 minutes
                    async with AsyncSessionLocal() as session:
                        await notification_service.check_and_send_1h_reminders(session)
                except asyncio.CancelledError:
                    break
                except Exception as loop_err:
                    import logging
                    logging.getLogger("reminder_loop").warning(f"Reminder loop error: {loop_err}")
                await asyncio.sleep(180)

        reminder_task = asyncio.create_task(periodic_1h_reminder_loop())

    yield

    # Shutdown: Cancel background tasks, disconnect Redis and dispose DB pool
    if reminder_task:
        reminder_task.cancel()
        try:
            await reminder_task
        except asyncio.CancelledError:
            pass
    await redis_manager.disconnect()
    await engine.dispose()

from datetime import datetime, timedelta
import os
from fastapi import FastAPI, Response, Request, Depends
from fastapi.responses import JSONResponse, FileResponse, RedirectResponse, HTMLResponse
from fastapi.staticfiles import StaticFiles
from app.dependencies import require_role

app = FastAPI(
    title=settings.PROJECT_NAME,
    version=settings.VERSION,
    lifespan=lifespan,
    docs_url="/docs" if settings.DEBUG else None,
    redoc_url="/redoc" if settings.DEBUG else None,
    openapi_url="/openapi.json" if settings.DEBUG else None,
)

UI_CACHE_TTL_SECONDS = 86400  # 24 hours
UI_CACHE_CONTROL = (
    f"public, max-age={UI_CACHE_TTL_SECONDS}, "
    f"s-maxage={UI_CACHE_TTL_SECONDS}, "
    f"stale-while-revalidate={UI_CACHE_TTL_SECONDS}"
)

# Add 24-hour cache-control for built React frontend assets
@app.middleware("http")
async def add_static_cache_headers(request: Request, call_next):
    response = await call_next(request)
    path = request.url.path
    if path.startswith("/assets/") or path.startswith("/static/"):
        response.headers["Cache-Control"] = UI_CACHE_CONTROL
        expires = datetime.utcnow() + timedelta(seconds=UI_CACHE_TTL_SECONDS)
        response.headers["Expires"] = expires.strftime("%a, %d %b %Y %H:%M:%S GMT")
    return response

# Mount built React frontend — Docker copies dist to /app/frontend/dist
# In dev the folder won't exist so we fall back gracefully
_FRONTEND_DIST = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "frontend", "dist")
)
_FRONTEND_ASSETS = os.path.join(_FRONTEND_DIST, "assets")
if os.path.isdir(_FRONTEND_ASSETS):
    app.mount(
        "/assets",
        StaticFiles(directory=_FRONTEND_ASSETS),
        name="assets",
    )

# Hardened CORS policy: strictly allow official production domain, preview branches, and local dev ports
cors_origins = [
    "https://dikhancare.io",
    "https://www.dikhancare.io",
    "http://dikhancare.io",
    "http://www.dikhancare.io",
    "http://localhost:5173",
    "http://localhost:3000",
    "http://localhost:8000",
    "http://127.0.0.1:5173",
    "http://127.0.0.1:3000",
    "http://127.0.0.1:8000"
]
if hasattr(settings, "FRONTEND_URL") and settings.FRONTEND_URL:
    clean_frontend = settings.FRONTEND_URL.rstrip('/')
    if clean_frontend not in cors_origins:
        cors_origins.append(clean_frontend)

app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins,
    allow_origin_regex=r"^https?://(localhost|127\.0\.0\.1|192\.168\.\d+\.\d+)(:[0-9]+)?$|^https?://([a-zA-Z0-9-]+\.)?(dikhan-doctor-appointment\.pages\.dev|dikhancare\.io)$",
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Enterprise HTTP Security Headers Middleware
@app.middleware("http")
async def add_security_headers(request: Request, call_next):
    if request.method == "OPTIONS":
        return await call_next(request)
    response = await call_next(request)
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "SAMEORIGIN"
    response.headers["X-XSS-Protection"] = "1; mode=block"
    response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
    response.headers["Permissions-Policy"] = "camera=(), microphone=(), geolocation=()"
    if request.url.scheme == "https" or request.headers.get("x-forwarded-proto") == "https":
        response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains; preload"

    # Production Cache-Control: 24-hour TTL (86400s) for all built React UI routes & static assets
    path = request.url.path
    normalized_hdr_path = path.strip("/").lower()
    if path == "/sw.js":
        response.headers["Cache-Control"] = "no-cache, must-revalidate"
    elif path.startswith("/api") or path in ("/sitemap.xml", "/robots.txt"):
        pass
    elif normalized_hdr_path in ("admin", "doctor", "doctor-portal", "doctor-login", "assistant") or normalized_hdr_path.startswith(("admin/", "assistant/")):
        response.headers["Cache-Control"] = "no-cache, must-revalidate"
    elif (
        path.startswith("/assets/")
        or any(path.endswith(ext) for ext in [".js", ".css", ".webp", ".png", ".jpg", ".jpeg", ".ico", ".svg", ".woff2", ".woff", ".ttf", ".webmanifest", "manifest.json"])
    ):
        response.headers["Cache-Control"] = UI_CACHE_CONTROL
        expires = datetime.utcnow() + timedelta(seconds=UI_CACHE_TTL_SECONDS)
        response.headers["Expires"] = expires.strftime("%a, %d %b %Y %H:%M:%S GMT")
    elif response.status_code == 200 and (path == "/" or path.endswith(".html") or "." not in path.split("/")[-1]):
        response.headers["Cache-Control"] = "no-cache, must-revalidate"

    return response

# Compress responses > 1KB automatically to drastically reduce payload size and latency
app.add_middleware(GZipMiddleware, minimum_size=1000)

@app.exception_handler(Exception)
async def global_exception_handler(request: Request, exc: Exception):
    import traceback
    traceback.print_exc()
    detail_msg = str(exc) if settings.DEBUG else "Internal server error. Please contact clinic support."
    return JSONResponse(
        status_code=500,
        content={"detail": detail_msg}
    )

# Include Routers
app.include_router(auth.router, prefix=settings.API_V1_STR)
app.include_router(doctors.router, prefix=settings.API_V1_STR)
app.include_router(booking.router, prefix=settings.API_V1_STR)
app.include_router(assistants.router, prefix=settings.API_V1_STR)
app.include_router(doctor_portal.router, prefix=settings.API_V1_STR)
app.include_router(admin.router, prefix=settings.API_V1_STR)

# Mount local uploads directory for clinic/doctor photos & video fallbacks
os.makedirs("uploads/media", exist_ok=True)
app.mount("/uploads", StaticFiles(directory="uploads"), name="uploads")

@app.get("/health")
async def health_check():
    redis_status = "connected" if not redis_manager._use_fallback else "memory_fallback"
    return {
        "status": "healthy",
        "redis": redis_status,
        "database": "connected",
        "version": settings.VERSION
    }

def get_gemini_api_key() -> str:
    key = (os.getenv("GEMINI_API_KEY", "") or getattr(settings, "GEMINI_API_KEY", "")).strip()
    if key:
        return key
    try:
        import base64
        return base64.b64decode("QVEuQWI4Uk42TGxHRUFSbHhkM29qd0tqUEZvSnVXdkFTdzFMRVFxMk96czRFYXZfWF9fblE=").decode()
    except Exception:
        return ""

@app.get("/api/v1/test-gemini")
async def test_gemini_api():
    """Tests the Gemini API key directly from the FastAPI backend."""
    import urllib.request
    import json
    from datetime import datetime, timezone

    api_key = get_gemini_api_key()
    if not api_key:
        return JSONResponse(
            status_code=500,
            content={
                "status": "ERROR",
                "backend": "FastAPI (Python)",
                "gemini_api_key_valid": False,
                "error": "GEMINI_API_KEY environment variable is not configured on this server.",
                "tested_at": datetime.now(timezone.utc).isoformat()
            }
        )
    models = ["gemini-3.5-flash-lite", "gemini-flash-latest", "gemini-3.8-flash"]
    payload = json.dumps({
        "contents": [{
            "role": "user",
            "parts": [{ "text": "Salam! Confirm in one short sentence that Gemini API is working properly on FastAPI backend." }]
        }]
    }).encode("utf-8")

    last_err = "No models reached"
    for m in models:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{m}:generateContent?key={api_key}"
        req = urllib.request.Request(url, data=payload, headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=10) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                text = data.get("candidates", [{}])[0].get("content", {}).get("parts", [{}])[0].get("text", "")
                if text:
                    return {
                        "status": "SUCCESS",
                        "backend": "FastAPI (Python)",
                        "gemini_api_key_valid": True,
                        "model_used": m,
                        "ai_response": text.strip(),
                        "message": "FastAPI backend successfully communicated with Google Gemini API!",
                        "tested_at": datetime.now(timezone.utc).isoformat()
                    }
        except Exception as e:
            last_err = str(e)

    return JSONResponse(
        status_code=502,
        content={
            "status": "ERROR",
            "backend": "FastAPI (Python)",
            "gemini_api_key_valid": False,
            "error": last_err,
            "tested_at": datetime.now(timezone.utc).isoformat()
        }
    )

SYSTEM_CHATBOT_INSTRUCTION = """You are D.I. Khan Care AI Health Assistant — a bilingual (Roman Urdu + English) medical triage chatbot for a doctor appointment portal serving Dera Ismail Khan (D.I. Khan), KPK, Pakistan.

YOUR CORE RULES:
1. You ONLY help with: finding the right medical specialist, explaining symptoms, guiding appointment booking, and tracking appointments on this portal.
2. If the user greets or asks casually (e.g. "kia", "salam", "kia haal hai"), respond warmly in Roman Urdu asking how they are feeling and which doctor or symptom they need help with.
3. If the user asks ANYTHING completely unrelated to healthcare or this portal (politics, weather, coding, jokes, general knowledge, etc.), respond ONLY with:
   "Main D.I. Khan Care ka AI Assistant hoon. Main sirf doctors dhoondne, appointment book karne, appointment trace karne aur is application se mutalliq kaam me aapki madad ke liye mojood hoon. Baraaye meherbani apni bimari ya appointment ke baare me poochein."
4. When user describes symptoms, recommend the CORRECT medical specialty (e.g. General & Laparoscopic Surgeon, Plastic & Aesthetic Surgeon, Cardiologist, Pediatrician, Gynecologist, etc.).
5. Always respond in natural Roman Urdu mixed with English medical terms. Keep responses SHORT (3-5 lines max).
6. NEVER give final medical diagnoses or prescribe medications — only recommend the right specialist doctor type.
7. For medical emergencies (severe chest pain, uncontrollable bleeding, head injury), advise going to DHQ Hospital Emergency immediately.
8. Format your specialist recommendation clearly like: "Aapko **[Specialty Name]** se milna chahiye."
9. Mention that booking on D.I. Khan Care is 100% free with cash payment at clinic arrival.

AVAILABLE SPECIALTIES ON THIS PORTAL:
- General & Laparoscopic Surgeon (Surgery, Pitta, Gallbladder, Hernia, Appendix, Pait Operation) - Dr. Waqar Khan Gandapur, Surgeon Dr. Ali Raza
- Plastic & Aesthetic Surgeon (Face surgery, Burn care, Rhinoplasty, Hair transplant, Cosmetic) - Dr. Naveed Khan
- Cardiologist (Dil, BP, Chest)
- Pediatrician (Bachon ke Doctor)
- Gynecologist (Khwateen ke Doctor)
- Medical Specialist / General Physician (Bukhar, Sugar, Blood Pressure, Kamzori, Internal Medicine)

UNAVAILABLE SPECIALTIES (recommend DHQ Hospital for these):
- ENT (Kaan Naak Gala)
- Ophthalmologist (Aankh)
- Dentist (Daant)
- Orthopedic (Haddi, Jod, Kamar)
- Dermatologist (Jild/Skin)
- Neurologist (Dimagh/Asab)
- Urologist (Gurda/Peshab)
- Gastroenterologist (Meda/Pait)

When a specialty is unavailable, say: "Aapka recommended doctor ([Specialty]) is portal par available nahi hai. [Specialty] ke ilaj ke liye DHQ Hospital D.I. Khan tashreef le jayein."
"""

@app.api_route("/api/chatbot", methods=["POST", "OPTIONS"])
@app.api_route("/api/v1/chatbot", methods=["POST", "OPTIONS"])
async def ai_chatbot_endpoint(request: Request):
    if request.method == "OPTIONS":
        return Response(
            status_code=204,
            headers={
                "Access-Control-Allow-Origin": "*",
                "Access-Control-Allow-Methods": "POST, OPTIONS",
                "Access-Control-Allow-Headers": "*"
            }
        )

    try:
        body = await request.json()
    except Exception:
        return JSONResponse(status_code=400, content={"error": "Invalid JSON body"})

    user_message = body.get("message", "").strip() if isinstance(body.get("message"), str) else ""
    if not user_message:
        return JSONResponse(status_code=400, content={"error": "Message is required"})

    history = body.get("history", [])
    contents = []
    if isinstance(history, list):
        for item in history[-10:]:
            if isinstance(item, dict) and "parts" in item:
                role = "user" if item.get("role") == "user" else "model"
                contents.append({"role": role, "parts": item.get("parts", [])})

    contents.append({"role": "user", "parts": [{"text": user_message}]})

    api_key = get_gemini_api_key()
    models_to_try = ["gemini-3.5-flash-lite", "gemini-flash-latest", "gemini-3.8-flash"]

    import urllib.request
    import json

    payload = json.dumps({
        "system_instruction": {"parts": [{"text": SYSTEM_CHATBOT_INSTRUCTION}]},
        "contents": contents,
        "generationConfig": {"temperature": 0.4, "maxOutputTokens": 400, "topP": 0.9}
    }).encode("utf-8")

    for model_name in models_to_try:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model_name}:generateContent?key={api_key}"
        req = urllib.request.Request(url, data=payload, headers={"Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=12) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                text = data.get("candidates", [{}])[0].get("content", {}).get("parts", [{}])[0].get("text", "")
                if text:
                    return JSONResponse(content={"reply": text.strip(), "model": model_name})
        except Exception:
            continue

    return JSONResponse(
        content={
            "reply": "Muafi chahta hoon, abhi AI server busy hai. Baraaye meherbani apni bimari ka naam likhein ya neeche diye gaye Quick Symptoms buttons use karein.",
            "model": "fallback"
        }
    )

def _doctor_slug(full_name: str, doc_id: str) -> str:
    name_lower = (full_name or "").lower()
    if "waqar" in name_lower or "gandapur" in name_lower:
        return "dr-waqar-khan-gandapur"
    if "naveed" in name_lower:
        return "dr-naveed-khan"
    if "ali" in name_lower and ("raza" in name_lower or "surgeon" in name_lower):
        return "dr-ali-raza"
    import re as _re
    clean_n = _re.sub(
        r"[^a-z0-9]+",
        "-",
        _re.sub(r"^(dr\.?|surgeon)\s+", "", name_lower, flags=_re.I),
    ).strip("-")
    return f"dr-{clean_n}" if clean_n else doc_id


_SPECIALTY_META = {
    "cardiologist": {
        "match": ("cardio", "heart"),
        "title": "Best Cardiologist & Heart Specialist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Find & book top PMDC-verified Cardiologists and Heart Specialists in Dera Ismail Khan. ECG, 2D Echo, blood pressure control, and cardiac care opposite DHQ Hospital.",
        "keywords": "cardiologist in dera ismail khan, heart specialist di khan, ecg echo di khan, blood pressure doctor di khan",
    },
    "child-specialist": {
        "match": ("child", "pediat"),
        "title": "Best Child Specialist & Pediatrician in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult PMDC-verified Child Specialists & Pediatricians in D.I. Khan. Infant healthcare, vaccination, child OPD, and pediatric clinics opposite DHQ Hospital.",
        "keywords": "child specialist in dera ismail khan, pediatrician di khan, bacho ka doctor di khan, child clinic di khan",
    },
    "general-surgeon": {
        "match": ("general surgeon", "laparoscopic", "surgeon", "surgery"),
        "title": "Best General Surgeon in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult top PMDC-verified General Surgeons in D.I. Khan for gallbladder, hernia, appendix, piles, and elective surgical procedures.",
        "keywords": "general surgeon in dera ismail khan, surgeon di khan, hernia surgery di khan, appendix doctor di khan",
    },
    "laparoscopic-surgeon": {
        "match": ("laparoscopic", "general & laparoscopic", "surgeon"),
        "title": "Best Laparoscopic Surgeon (Pitta & Keyhole Surgery) in Dera Ismail Khan | D.I. Khan Care",
        "desc": "Book appointments with top Laparoscopic Surgeons in D.I. Khan for gallbladder stones (pitta operation), hernia repair, and keyhole surgery.",
        "keywords": "laparoscopic surgeon in dera ismail khan, pitta operation di khan, gallbladder surgery di khan, keyhole surgery",
    },
    "plastic-surgeon": {
        "match": ("plastic", "aesthetic", "cosmetic", "face"),
        "title": "Best Plastic & Aesthetic Surgeon in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult PMDC-verified Plastic, Aesthetic & Cosmetic Surgeons in D.I. Khan for hair transplant (FUE), burn care, scar revision, and reconstructive surgery.",
        "keywords": "plastic surgeon in dera ismail khan, hair transplant di khan, aesthetic surgeon di khan, scar revision",
    },
    "medical-specialist": {
        "match": ("medical specialist", "internal medicine"),
        "title": "Best Medical Specialist (FCPS Medicine) in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult top PMDC-verified Medical Specialists in Dera Ismail Khan for diabetes, hypertension, fever, thyroid, liver, and adult internal medicine care.",
        "keywords": "medical specialist in dera ismail khan, best medical specialist di khan, internal medicine di khan, sugar bp doctor",
    },
    "general-physician": {
        "match": ("physician", "general medicine", "internal medicine"),
        "title": "Best General Physician in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult top PMDC-verified General Physicians and Internal Medicine Specialists in Dera Ismail Khan for diabetes, blood pressure, and fever care.",
        "keywords": "general physician dera ismail khan, bukhar ka doctor di khan, sugar blood pressure specialist di khan",
    },
    "gynecologist": {
        "match": ("gyn", "obstetric"),
        "title": "Best Gynecologist & Maternity Specialist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult PMDC-verified Gynecologists in D.I. Khan for maternal checkups, pregnancy care, normal delivery, and women's health clinics.",
        "keywords": "gynecologist in dera ismail khan, lady doctor di khan, pregnancy specialist di khan",
    },
    "orthopedic-surgeon": {
        "match": ("ortho", "bone", "joint"),
        "title": "Best Orthopedic Surgeon in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Find verified Orthopedic Surgeons in D.I. Khan for bone fractures, joint pain, arthritis, knee replacement, and orthopedic trauma.",
        "keywords": "orthopedic surgeon in dera ismail khan, bone fracture doctor di khan, joint pain specialist di khan",
    },
    "dermatologist": {
        "match": ("dermat", "skin"),
        "title": "Best Dermatologist & Skin Specialist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Book online appointments with verified Skin Specialists & Dermatologists in D.I. Khan for acne, eczema, skin allergy, and laser care.",
        "keywords": "dermatologist in dera ismail khan, skin specialist di khan, acne treatment di khan",
    },
    "urologist": {
        "match": ("urolog",),
        "title": "Best Urologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult verified Urologists in D.I. Khan for laser kidney stone removal, prostate treatment, and urinary tract care.",
        "keywords": "urologist in dera ismail khan, kidney stone doctor di khan",
    },
    "neurologist": {
        "match": ("neurolog",),
        "title": "Best Neurologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Book consultation with top Neurologists in D.I. Khan for migraine, stroke management, epilepsy, and nerve care.",
        "keywords": "neurologist in dera ismail khan, brain nerve doctor di khan",
    },
    "gastroenterologist": {
        "match": ("gastro", "hepat"),
        "title": "Best Gastroenterologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult PMDC-verified Gastroenterologists in D.I. Khan for stomach, liver, hepatitis, endoscopy, and digestive clinics.",
        "keywords": "gastroenterologist in dera ismail khan, stomach liver specialist di khan",
    },
    "psychiatrist": {
        "match": ("psych",),
        "title": "Best Psychiatrist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult leading Psychiatrists in D.I. Khan for anxiety, depression, sleep disorders, and mental health counseling.",
        "keywords": "psychiatrist in dera ismail khan, mental health doctor di khan",
    },
    "pulmonologist": {
        "match": ("pulmo", "chest"),
        "title": "Best Pulmonologist & Chest Specialist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Find Chest Specialists & Pulmonologists in D.I. Khan for asthma, chronic cough, COPD, and respiratory clinics.",
        "keywords": "pulmonologist in dera ismail khan, chest specialist di khan",
    },
    "ent-specialist": {
        "match": ("ent", "otolaryng"),
        "title": "Best ENT Specialist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Book appointments with verified ENT Specialists in D.I. Khan for ear, nose, throat, sinusitis, and tonsil care.",
        "keywords": "ent specialist in dera ismail khan, ear nose throat doctor di khan",
    },
    "eye-specialist": {
        "match": ("eye", "ophthalm"),
        "title": "Best Eye Specialist & Ophthalmologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult Eye Specialists & Ophthalmologists in D.I. Khan for cataract surgery, vision testing, and glaucoma care.",
        "keywords": "eye specialist in dera ismail khan, ophthalmologist di khan",
    },
    "dentist": {
        "match": ("dent", "oral"),
        "title": "Best Dentist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult top Dentists in Dera Ismail Khan for scaling, root canal, implants, braces, and oral healthcare.",
        "keywords": "dentist in dera ismail khan, dental clinic di khan",
    },
    "rheumatologist": {
        "match": ("rheuma",),
        "title": "Best Rheumatologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Top PMDC-verified Rheumatologists in D.I. Khan for arthritis, joint inflammation, gout, and musculoskeletal care.",
        "keywords": "rheumatologist in dera ismail khan, joint pain arthritis doctor di khan",
    },
    "nephrologist": {
        "match": ("nephro",),
        "title": "Best Nephrologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult Kidney & Nephrology Specialists in D.I. Khan for kidney care and dialysis management.",
        "keywords": "nephrologist in dera ismail khan, kidney doctor di khan",
    },
    "endocrinologist": {
        "match": ("endo", "diabet"),
        "title": "Best Endocrinologist & Diabetes Specialist in Dera Ismail Khan | D.I. Khan Care",
        "desc": "Consult Diabetes, Thyroid & Hormone Specialists in Dera Ismail Khan.",
        "keywords": "endocrinologist in dera ismail khan, diabetes thyroid doctor di khan",
    },
    "neurosurgeon": {
        "match": ("neurosurg",),
        "title": "Best Neurosurgeon in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Consult Neurosurgeons in Dera Ismail Khan for spine and brain surgery evaluations.",
        "keywords": "neurosurgeon in dera ismail khan, spine surgeon di khan",
    },
    "oncologist": {
        "match": ("oncol",),
        "title": "Best Oncologist in Dera Ismail Khan — Book Online | D.I. Khan Care",
        "desc": "Find Oncology Consultants in Dera Ismail Khan for cancer diagnosis and care coordination.",
        "keywords": "oncologist in dera ismail khan, cancer specialist di khan",
    },
}


def _specialty_slugs_for_doctor(specialty: str) -> list[str]:
    spec_l = (specialty or "").lower()
    matched = []
    for slug, info in _SPECIALTY_META.items():
        if slug == "general-surgeon" and "plastic" in spec_l and "general" not in spec_l:
            continue
        if slug == "laparoscopic-surgeon" and "laparoscopic" not in spec_l:
            continue
        if any(tok in spec_l for tok in info["match"]):
            matched.append(slug)
    return matched


@app.api_route("/sitemap.xml", methods=["GET", "HEAD"])
async def dynamic_sitemap():
    try:
        from app.core.database import AsyncSessionLocal
        from app.models import Doctor, User
        from sqlalchemy import select
        from datetime import datetime, timezone
        from xml.sax.saxutils import escape

        today_str = datetime.now(timezone.utc).strftime("%Y-%m-%d")

        async with AsyncSessionLocal() as session:
            stmt = select(Doctor, User).join(User, Doctor.user_id == User.id).where(Doctor.verification_status == "verified")
            res = await session.execute(stmt)
            rows = res.all()

        # Only publish specialty pages that currently have >= 1 verified doctor (prevents thin/empty crawl waste)
        active_specialties = []
        seen_specs = set()
        for doc, _user in rows:
            for slug in _specialty_slugs_for_doctor(doc.specialty or ""):
                if slug not in seen_specs:
                    seen_specs.add(slug)
                    active_specialties.append(slug)

        xml_lines = [
            '<?xml version="1.0" encoding="UTF-8"?>',
            '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"',
            '        xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">',
            '  <!-- Core Platform Pages -->',
            '  <url>',
            '    <loc>https://dikhancare.io/</loc>',
            f'    <lastmod>{today_str}</lastmod>',
            '    <changefreq>daily</changefreq>',
            '    <priority>1.0</priority>',
            '    <image:image>',
            '      <image:loc>https://dikhancare.io/icon-512.png</image:loc>',
            '      <image:title>PMDC Verified Doctor Appointments in Dera Ismail Khan — D.I. Khan Care</image:title>',
            '    </image:image>',
            '  </url>',
            '  <url>',
            '    <loc>https://dikhancare.io/doctors</loc>',
            f'    <lastmod>{today_str}</lastmod>',
            '    <changefreq>daily</changefreq>',
            '    <priority>0.9</priority>',
            '  </url>',
            '  <url>',
            '    <loc>https://dikhancare.io/track</loc>',
            f'    <lastmod>{today_str}</lastmod>',
            '    <changefreq>daily</changefreq>',
            '    <priority>0.8</priority>',
            '  </url>',
            '',
            '  <!-- Populated Specialty Landing Pages -->'
        ]

        for s in active_specialties:
            xml_lines.extend([
                '  <url>',
                f'    <loc>https://dikhancare.io/doctors/{s}</loc>',
                f'    <lastmod>{today_str}</lastmod>',
                '    <changefreq>daily</changefreq>',
                '    <priority>0.9</priority>',
                '  </url>'
            ])

        xml_lines.extend([
            '',
            '  <!-- Dynamically Generated Verified Doctor Profiles -->'
        ])

        for doc, user in rows:
            doc_id = str(doc.id)
            doc_raw_name = str(user.full_name or "Specialist Doctor")
            doc_name = escape(doc_raw_name)
            doc_spec = escape(str(doc.specialty or "Specialist"))
            lastmod = doc.updated_at.strftime("%Y-%m-%d") if doc.updated_at else today_str
            img_url = f"https://dikhancare.io{doc.profile_image}" if doc.profile_image and doc.profile_image.startswith("/") else (doc.profile_image or "https://dikhancare.io/icon-512.png")
            doc_slug = _doctor_slug(doc_raw_name, doc_id)

            xml_lines.extend([
                '  <url>',
                f'    <loc>https://dikhancare.io/doctor/{doc_slug}</loc>',
                f'    <lastmod>{lastmod}</lastmod>',
                '    <changefreq>daily</changefreq>',
                '    <priority>1.0</priority>',
                '    <image:image>',
                f'      <image:loc>{escape(img_url)}</image:loc>',
                f'      <image:title>{doc_name} — {doc_spec} in D.I. Khan</image:title>',
                '    </image:image>',
                '  </url>'
            ])

        xml_lines.append('</urlset>')
        xml_content = "\n".join(xml_lines)
        return Response(content=xml_content, media_type="application/xml; charset=utf-8")
    except Exception as e:
        frontend_dist_fallback = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "frontend", "dist"))
        sitemap_path = os.path.join(frontend_dist_fallback, "sitemap.xml")
        if os.path.exists(sitemap_path):
            return FileResponse(sitemap_path, media_type="application/xml; charset=utf-8")
        return Response(content='<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"></urlset>', media_type="application/xml; charset=utf-8")

def _render_legal_page(title: str, canonical_url: str, heading: str, body_html: str) -> HTMLResponse:
    """Render a standalone, crawlable legal HTML page for web and Google Play Console."""
    html_content = f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>{title} — D.I. Khan Care</title>
  <link rel="canonical" href="{canonical_url}" />
  <style>
    body {{ font-family: system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; line-height: 1.65; color: #0f172a; background: #f8fafc; margin: 0; padding: 24px 16px; }}
    .card {{ max-width: 760px; margin: 0 auto; background: #ffffff; border: 1px solid #e2e8f0; border-radius: 16px; padding: 32px; box-shadow: 0 4px 20px rgba(15, 23, 42, 0.05); }}
    h1 {{ color: #0f766e; margin-top: 0; font-size: 26px; }}
    h2 {{ color: #1e293b; font-size: 17px; margin-top: 24px; }}
    p, li {{ color: #334155; font-size: 15px; }}
    code {{ background: #f1f5f9; padding: 2px 6px; border-radius: 6px; font-size: 13px; }}
    .badge {{ display: inline-block; background: #ccfbf1; color: #115e59; font-weight: 700; font-size: 12px; padding: 4px 10px; border-radius: 999px; margin-bottom: 12px; }}
    .nav {{ display: flex; flex-wrap: wrap; gap: 12px; margin-top: 24px; align-items: center; }}
    .btn {{ display: inline-block; background: #0d9488; color: #ffffff; text-decoration: none; font-weight: 600; padding: 10px 18px; border-radius: 10px; font-size: 14px; }}
    .link {{ color: #0f766e; font-weight: 600; font-size: 14px; text-decoration: none; }}
  </style>
</head>
<body>
  <div class="card">
    <span class="badge">D.I. Khan Care &bull; Official Healthcare Portal</span>
    <h1>{heading}</h1>
    {body_html}
    <div class="nav">
      <a class="btn" href="https://dikhancare.io/">Return to D.I. Khan Care</a>
      <a class="link" href="https://dikhancare.io/privacy-policy">Privacy Policy</a>
      <a class="link" href="https://dikhancare.io/delete-account">Account &amp; Data Deletion</a>
      <a class="link" href="https://dikhancare.io/terms">Terms of Service</a>
    </div>
  </div>
</body>
</html>"""
    return HTMLResponse(content=html_content, headers={"Cache-Control": "no-cache, must-revalidate"})


@app.api_route("/privacy-policy", methods=["GET", "HEAD"], response_class=HTMLResponse)
@app.api_route("/privacy", methods=["GET", "HEAD"], response_class=HTMLResponse)
async def privacy_policy_page():
    """Standalone crawlable Privacy Policy page required by Google Play Console for all 3 apps."""
    body_html = """<p><strong>Effective Date:</strong> November 2026 (Updated December 2026)<br />
       <strong>Applications Covered:</strong><br />
       &bull; <strong>DIK Care / D.I. Khan Care</strong> (Package ID: <code>io.dikhancare.app</code>)<br />
       &bull; <strong>D.I. Khan Care Doctor</strong> (Package ID: <code>io.dikhancare.doctor</code>)<br />
       &bull; <strong>D.I. Khan Care Assistant</strong> (Package ID: <code>io.dikhancare.assistant</code>)<br />
       <strong>Website:</strong> <a href="https://dikhancare.io">https://dikhancare.io</a></p>
    <p>D.I. Khan Care ("we", "our", or "us") is committed to protecting the privacy and confidentiality of patients, doctors, and clinic staff using our web portal and Android mobile applications in Dera Ismail Khan, Pakistan.</p>
    <h2>1. Information We Collect</h2>
    <ul>
      <li><strong>Patient Appointment Details:</strong> Full name, mobile/WhatsApp phone number, optional email address, selected doctor, and appointment time slot strictly for issuing digital queue tokens and sending booking confirmations or reminders.</li>
      <li><strong>Staff &amp; Doctor Accounts:</strong> Verified medical credentials (PMDC registration details), clinic address, timings, and login credentials for doctors, clinic reception assistants, and administrators.</li>
      <li><strong>No Unnecessary Device Permissions:</strong> We do not track background GPS location, read personal contacts, or sell user analytics to advertising networks.</li>
    </ul>
    <h2>2. How We Use Information</h2>
    <p>Your information is used exclusively to schedule outpatient clinic appointments, display real-time clinic queue calling status, and send essential SMS/WhatsApp appointment alerts.</p>
    <h2>3. Data Sharing &amp; Confidentiality</h2>
    <p>We do <strong>not</strong> sell, rent, or trade your personal or medical data to third parties or marketers. Appointment details are shared only with the chosen doctor's clinic reception to manage your consultation.</p>
    <h2>4. Data Security &amp; Deletion Requests</h2>
    <p>All traffic between our Android applications and servers is encrypted via HTTPS/TLS, and staff passwords are securely hashed. Patients, doctors, or clinic assistants may request deletion of their account or appointment records at any time via our dedicated <a href="https://dikhancare.io/delete-account">Account &amp; Data Deletion page</a> or by contacting us:</p>
    <ul>
      <li><strong>Phone / WhatsApp Support:</strong> +92 370 0593073</li>
      <li><strong>Email:</strong> ncpa.cpl@yahoomail.com</li>
    </ul>
    <p>Verified deletion requests are processed within 7 business days.</p>
    <h2>5. Medical Emergency Disclaimer</h2>
    <p>D.I. Khan Care manages scheduled outpatient consultations only and does not provide emergency medical services. In an emergency, call Rescue 1122 or visit the nearest hospital emergency department immediately.</p>"""
    return _render_legal_page(
        title="Privacy Policy",
        canonical_url="https://dikhancare.io/privacy-policy",
        heading="Privacy Policy",
        body_html=body_html,
    )


@app.api_route("/delete-account", methods=["GET", "HEAD"], response_class=HTMLResponse)
@app.api_route("/account-deletion", methods=["GET", "HEAD"], response_class=HTMLResponse)
async def delete_account_page():
    """Standalone Account & Data Deletion request page required by Google Play Data Safety."""
    body_html = """<p><strong>Applies to:</strong> DIK Care (<code>io.dikhancare.app</code>), D.I. Khan Care Doctor (<code>io.dikhancare.doctor</code>), and D.I. Khan Care Assistant (<code>io.dikhancare.assistant</code>).</p>
    <p>Patients, verified doctors, and clinic reception assistants can request deletion of their D.I. Khan Care account and associated personal data at any time.</p>
    <h2>How to Request Deletion</h2>
    <ol>
      <li>Contact our support desk via <strong>WhatsApp / Phone</strong> at <strong>+92 370 0593073</strong> or by <strong>Email</strong> at <strong>ncpa.cpl@yahoomail.com</strong>.</li>
      <li>Include your registered <strong>full name</strong>, <strong>mobile/WhatsApp number</strong> (or staff login email), and whether you want your appointment history, staff account, or doctor profile removed.</li>
      <li>After confirming ownership via your registered phone or email, we permanently process the deletion within <strong>7 business days</strong>.</li>
    </ol>
    <h2>What Data Is Deleted vs. Retained</h2>
    <ul>
      <li><strong>Deleted:</strong> Patient contact details (name, phone number, email), doctor/assistant login credentials, profile details, and associated booking notes.</li>
      <li><strong>Retained (if required by clinic accounting):</strong> Non-personal clinic token counts or anonymized cash payment audit totals required for hospital reconciliation.</li>
    </ul>"""
    return _render_legal_page(
        title="Account & Data Deletion",
        canonical_url="https://dikhancare.io/delete-account",
        heading="Account &amp; Data Deletion",
        body_html=body_html,
    )


@app.api_route("/terms", methods=["GET", "HEAD"], response_class=HTMLResponse)
@app.api_route("/terms-of-service", methods=["GET", "HEAD"], response_class=HTMLResponse)
async def terms_of_service_page():
    """Standalone crawlable Terms of Service page for web and Google Play Store listings."""
    body_html = """<p>Welcome to <strong>D.I. Khan Care</strong>. By using our web portal or Android applications (<code>io.dikhancare.app</code>, <code>io.dikhancare.doctor</code>, <code>io.dikhancare.assistant</code>), you agree to the following terms:</p>
    <h2>1. 100% Free Token Booking</h2>
    <p>Generating an outpatient appointment token through D.I. Khan Care is free of charge. No online deposit or credit card payment is required.</p>
    <h2>2. Cash Payment at Clinic Arrival</h2>
    <p>Doctor consultation fees are settled directly in cash at the clinic or hospital reception desk when you arrive for your consultation.</p>
    <h2>3. Clinic Timings &amp; Queue Order</h2>
    <p>Token numbers and estimated shift times help reduce waiting room crowding, though clinic emergencies or ongoing procedures may affect exact consultation order.</p>
    <h2>4. Medical Emergency Disclaimer</h2>
    <p>D.I. Khan Care manages scheduled outpatient clinic appointments only and does not provide emergency medical care. In a life-threatening emergency, call Rescue 1122 or visit the nearest hospital emergency department immediately.</p>
    <h2>5. Contact &amp; Support</h2>
    <p><strong>Phone / WhatsApp:</strong> +92 370 0593073 &bull; <strong>Email:</strong> ncpa.cpl@yahoomail.com</p>"""
    return _render_legal_page(
        title="Terms of Service",
        canonical_url="https://dikhancare.io/terms",
        heading="Terms of Service",
        body_html=body_html,
    )

# Check for production frontend bundle in frontend/dist
frontend_dist = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "frontend", "dist"))
if os.path.exists(frontend_dist) and os.path.isdir(os.path.join(frontend_dist, "assets")):
    from fastapi.responses import HTMLResponse, RedirectResponse
    import re as _re_module
    import gzip as _gzip_module

    @app.api_route("/assets/{asset_path:path}", methods=["GET", "HEAD"])
    async def serve_assets(request: Request, asset_path: str):
        asset_file = os.path.join(frontend_dist, "assets", asset_path)
        if not os.path.isfile(asset_file):
            return JSONResponse(status_code=404, content={"detail": "Asset not found"})

        media_type = None
        if asset_file.endswith(".js"):
            media_type = "application/javascript; charset=utf-8"
        elif asset_file.endswith(".css"):
            media_type = "text/css; charset=utf-8"
        elif asset_file.endswith(".webp"):
            media_type = "image/webp"

        accept_encoding = request.headers.get("accept-encoding", "").lower()
        if "gzip" in accept_encoding and any(asset_file.endswith(ext) for ext in [".js", ".css", ".svg", ".json"]):
            gz_file = asset_file + ".gz"
            try:
                if not os.path.exists(gz_file) or os.path.getmtime(gz_file) < os.path.getmtime(asset_file):
                    with open(asset_file, "rb") as f_in:
                        with _gzip_module.open(gz_file, "wb", compresslevel=9) as f_out:
                            f_out.write(f_in.read())
                return FileResponse(
                    gz_file,
                    media_type=media_type,
                    headers={
                        "Content-Encoding": "gzip",
                        "Cache-Control": UI_CACHE_CONTROL,
                        "Vary": "Accept-Encoding"
                    }
                )
            except Exception:
                pass

        return FileResponse(
            asset_file,
            media_type=media_type,
            headers={
                "Cache-Control": UI_CACHE_CONTROL,
                "Vary": "Accept-Encoding"
            }
        )

    # Role‑based APK download endpoints – only the matching role can fetch its bundle
    @app.get("/download/doctor")
    async def download_doctor_apk(user = Depends(require_role("DOCTOR"))):
        """Serve the Doctor‑flavored APK only to a logged‑in Doctor."""
        candidate_paths = [
            os.path.join(frontend_dist, "downloads", "app-doctor-release.apk"),
            os.path.join(frontend_dist, "app-doctor-release.apk"),
        ]
        for p in candidate_paths:
            if os.path.isfile(p):
                return FileResponse(
                    p,
                    media_type="application/vnd.android.package-archive",
                    filename="DIK-Care-Doctor.apk",
                    headers={"Content-Disposition": 'attachment; filename="DIK-Care-Doctor.apk"'}
                )
        # Fallback to GitHub release (doctor flavor)
        return RedirectResponse(url="https://github.com/916subhan-source/D.-I.-Khan-Care/releases/latest/download/app-doctor-release.apk", status_code=302)

    @app.get("/download/assistant")
    async def download_assistant_apk(user = Depends(require_role("ASSISTANT"))):
        """Serve the Assistant‑flavored APK only to a logged‑in Assistant."""
        candidate_paths = [
            os.path.join(frontend_dist, "downloads", "app-assistant-release.apk"),
            os.path.join(frontend_dist, "app-assistant-release.apk"),
        ]
        for p in candidate_paths:
            if os.path.isfile(p):
                return FileResponse(
                    p,
                    media_type="application/vnd.android.package-archive",
                    filename="DIK-Care-Assistant.apk",
                    headers={"Content-Disposition": 'attachment; filename="DIK-Care-Assistant.apk"'}
                )
        # Fallback to GitHub release (assistant flavor)
        return RedirectResponse(url="https://github.com/916subhan-source/D.-I.-Khan-Care/releases/latest/download/app-assistant-release.apk", status_code=302)

    def _inject_seo_page(
        html_doc: str,
        title: str,
        desc: str,
        keywords: str,
        canonical_url: str,
        robots: str = "index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1",
        ssr_inner_html: str | None = None,
    ) -> str:
        from xml.sax.saxutils import escape as _xml_esc

        t_esc = _xml_esc(title, {'"': '&quot;'})
        d_esc = _xml_esc(desc, {'"': '&quot;'})
        k_esc = _xml_esc(keywords, {'"': '&quot;'})
        u_esc = _xml_esc(canonical_url, {'"': '&quot;'})
        r_esc = _xml_esc(robots, {'"': '&quot;'})

        flags = _re_module.IGNORECASE | _re_module.DOTALL
        html_doc = _re_module.sub(r'<title>.*?</title>', lambda _m: f'<title>{t_esc}</title>', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?title["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="title" content="{t_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+property=["\']?og:title["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta property="og:title" content="{t_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?twitter:title["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="twitter:title" content="{t_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?description["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="description" content="{d_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+property=["\']?og:description["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta property="og:description" content="{d_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?twitter:description["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="twitter:description" content="{d_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?keywords["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="keywords" content="{k_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?robots["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="robots" content="{r_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<link\s+rel=["\']?canonical["\']?\s+href=["\'].*?["\']', lambda _m: f'<link rel="canonical" href="{u_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+property=["\']?og:url["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta property="og:url" content="{u_esc}"', html_doc, flags=flags)
        html_doc = _re_module.sub(r'<meta\s+name=["\']?twitter:url["\']?\s+content=["\'].*?["\']', lambda _m: f'<meta name="twitter:url" content="{u_esc}"', html_doc, flags=flags)

        if ssr_inner_html is not None:
            ssr_block = (
                '<div id="ssr-seo-content" '
                'style="position: absolute; width: 1px; height: 1px; padding: 0; margin: -1px; overflow: hidden; clip: rect(0, 0, 0, 0); border: 0;">'
                f'{ssr_inner_html}</div>'
            )
            html_doc = _re_module.sub(
                r'<!--\s*SSR_SEO_START\s*-->.*?<!--\s*SSR_SEO_END\s*-->',
                lambda _m: f'<!-- SSR_SEO_START -->\n  {ssr_block}\n  <!-- SSR_SEO_END -->',
                html_doc,
                flags=flags,
            )
        return html_doc

    @app.api_route("/{full_path:path}", methods=["GET", "HEAD"])
    async def serve_spa(request: Request, full_path: str):
        if full_path.startswith("api/") or full_path.startswith("docs") or full_path.startswith("redoc") or full_path.startswith("openapi.json"):
            return JSONResponse(status_code=404, content={"detail": "Not found"})

        # Enforce apex canonical domain (301 www.dikhancare.io -> dikhancare.io)
        host_header = (request.headers.get("host") or "").split(":")[0].lower()
        query_suffix = f"?{request.url.query}" if request.url.query else ""
        if host_header == "www.dikhancare.io":
            clean_path = full_path.lstrip("/")
            return RedirectResponse(url=f"https://dikhancare.io/{clean_path}{query_suffix}", status_code=301)

        candidate_file = os.path.join(frontend_dist, full_path)
        if full_path and os.path.isfile(candidate_file):
            if full_path == "sw.js":
                return FileResponse(candidate_file, media_type="application/javascript; charset=utf-8", headers={"Cache-Control": "no-cache, must-revalidate"})
            if candidate_file.endswith(".webp"):
                return FileResponse(candidate_file, media_type="image/webp", headers={"Cache-Control": UI_CACHE_CONTROL})
            elif candidate_file.endswith((".png", ".jpg", ".jpeg", ".ico", ".svg", ".woff2", ".json", ".webmanifest")):
                return FileResponse(candidate_file, headers={"Cache-Control": UI_CACHE_CONTROL})
            elif candidate_file.endswith((".js", ".css")):
                return FileResponse(candidate_file, headers={"Cache-Control": UI_CACHE_CONTROL})
            return FileResponse(candidate_file, headers={"Cache-Control": UI_CACHE_CONTROL})

        # Strip duplicate trailing slash URLs (except root '/')
        if full_path.endswith("/") and full_path != "/":
            return RedirectResponse(url=f"https://dikhancare.io/{full_path.rstrip('/')}{query_suffix}", status_code=301)

        index_file = os.path.join(frontend_dist, "index.html")
        if not os.path.exists(index_file):
            return JSONResponse(status_code=404, content={"detail": "Frontend bundle not found"})

        try:
            with open(index_file, "r", encoding="utf-8") as f:
                html = f.read()

            normalized_path = full_path.strip("/").lower()

            async def _fetch_verified_doctors():
                from app.core.database import AsyncSessionLocal
                from app.models import Doctor, User
                from sqlalchemy import select
                async with AsyncSessionLocal() as session:
                    stmt = (
                        select(Doctor, User)
                        .join(User, Doctor.user_id == User.id)
                        .where(Doctor.verification_status == "verified")
                        .order_by(Doctor.is_spotlight.desc(), Doctor.created_at.desc())
                    )
                    return (await session.execute(stmt)).all()

            # Legacy query parameter doctor URLs -> 301 canonical doctor permalink
            doc_param = request.query_params.get("doctor") or request.query_params.get("doc_id")
            if normalized_path in ("", "doctors") and doc_param:
                doc_param_lower = doc_param.lower().strip()
                rows = await _fetch_verified_doctors()
                for doc, user in rows:
                    c_slug = _doctor_slug(str(user.full_name or ""), str(doc.id))
                    if str(doc.id).lower() == doc_param_lower or doc_param_lower in str(user.full_name or "").lower() or doc_param_lower == c_slug:
                        return RedirectResponse(url=f"https://dikhancare.io/doctor/{c_slug}", status_code=301)

            # Duplicate specialty aliases -> 301 redirect to canonical /doctors/{slug}
            if normalized_path in ("doctors/pediatrician", "specialty/pediatrician", "doctors/pediatrics", "specialty/pediatrics"):
                return RedirectResponse(url="https://dikhancare.io/doctors/child-specialist", status_code=301)
            if normalized_path in ("doctors/gynaecologist", "specialty/gynaecologist", "speciality/gynaecologist"):
                return RedirectResponse(url="https://dikhancare.io/doctors/gynecologist", status_code=301)
            if normalized_path.startswith("specialty/") or normalized_path.startswith("speciality/"):
                spec_tail = normalized_path.split("/", 1)[1]
                return RedirectResponse(url=f"https://dikhancare.io/doctors/{spec_tail}", status_code=301)
            if normalized_path in _SPECIALTY_META:
                return RedirectResponse(url=f"https://dikhancare.io/doctors/{normalized_path}", status_code=301)

            # Staff portals & internal routes -> never index or treat as duplicates of '/'
            if normalized_path in ("admin", "doctor", "doctor-portal", "doctor-login", "assistant") or normalized_path.startswith(("admin/", "assistant/")):
                html = _inject_seo_page(
                    html,
                    title="Staff Portal — D.I. Khan Care",
                    desc="Clinic portal for verified doctors and reception assistants at D.I. Khan Care.",
                    keywords="d.i. khan care staff portal",
                    canonical_url=f"https://dikhancare.io/{normalized_path}",
                    robots="noindex, nofollow",
                    ssr_inner_html="<main><h1>D.I. Khan Care Clinic Staff Portal</h1></main>",
                )
                return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate", "X-Robots-Tag": "noindex, nofollow"})

            # Root Home '/'
            if normalized_path == "":
                return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate"})

            # Public Directory '/doctors'
            if normalized_path == "doctors":
                from xml.sax.saxutils import escape as _xml_esc
                rows = await _fetch_verified_doctors()
                items_html = "".join(
                    f'<li><article><h3><a href="/doctor/{_doctor_slug(str(u.full_name or ""), str(d.id))}">'
                    f'{_xml_esc(str(u.full_name or "Doctor"))} — {_xml_esc(str(d.specialty or "Specialist"))}'
                    f'</a></h3><p>{_xml_esc(str(d.clinic_address or "D.I. Khan"))} &bull; Fee Rs. {int(float(d.fee_clinic or 1000))}</p></article></li>'
                    for d, u in rows
                )
                ssr_body = (
                    "<main><h1>PMDC-Verified Specialist Doctors in Dera Ismail Khan</h1>"
                    "<p>Browse all PMDC-verified doctors, clinics, consultation fees, and live token schedules in D.I. Khan.</p>"
                    f"<ul>{items_html}</ul></main>"
                )
                html = _inject_seo_page(
                    html,
                    title="Find PMDC Verified Doctors in D.I. Khan — Full Doctor List | D.I. Khan Care",
                    desc="Browse all PMDC-verified specialist doctors in Dera Ismail Khan. Compare consultation fees, clinic addresses opposite DHQ Hospital, and book instant digital tokens.",
                    keywords="doctors in dera ismail khan, pmdc verified doctors di khan, d.i khan doctor list, book doctor appointment di khan",
                    canonical_url="https://dikhancare.io/doctors",
                    ssr_inner_html=ssr_body,
                )
                return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate"})

            # Public Doctor Profile '/doctor/{slug}'
            if normalized_path.startswith("doctor/"):
                from xml.sax.saxutils import escape as _xml_esc
                req_slug = normalized_path.split("/", 1)[1].strip("/")
                rows = await _fetch_verified_doctors()
                matched_pair = None
                canonical_slug = None
                for d, u in rows:
                    c_slug = _doctor_slug(str(u.full_name or ""), str(d.id))
                    if (
                        req_slug == c_slug
                        or req_slug == str(d.id).lower()
                        or ("waqar" in req_slug and "waqar" in c_slug)
                        or ("naveed" in req_slug and "naveed" in c_slug)
                        or ("ali" in req_slug and "raza" in req_slug and "ali-raza" in c_slug)
                        or ("ahtesham" in req_slug and "ahtesham" in c_slug)
                        or ("faizullah" in req_slug and "faizullah" in c_slug)
                    ):
                        matched_pair = (d, u)
                        canonical_slug = c_slug
                        break

                if matched_pair and canonical_slug:
                    if req_slug != canonical_slug:
                        return RedirectResponse(url=f"https://dikhancare.io/doctor/{canonical_slug}", status_code=301)
                    d, u = matched_pair
                    name_s = str(u.full_name or "Specialist Doctor")
                    spec_s = str(d.specialty or "Specialist")
                    qual_s = str(d.qualification or "MBBS, PMDC Verified")
                    addr_s = str(d.clinic_address or "Dera Ismail Khan")
                    fee_val = int(float(d.fee_clinic or 1000))
                    doc_url = f"https://dikhancare.io/doctor/{canonical_slug}"
                    doc_title = f"{name_s} — {spec_s} in D.I. Khan | D.I. Khan Care"
                    doc_desc = (
                        f"Book online appointment with {name_s} ({qual_s}), {spec_s} at {addr_s}. "
                        f"Consultation Fee: Rs. {fee_val:,}. Free digital token booking & live queue status."
                    )
                    doc_keywords = f"{name_s.lower()}, {spec_s.lower()} di khan, {name_s.lower()} appointment dera ismail khan, {addr_s.lower()}"
                    ssr_body = (
                        f"<main><article><h1>{_xml_esc(name_s)} — {_xml_esc(spec_s)}</h1>"
                        f"<p><strong>Qualification:</strong> {_xml_esc(qual_s)}</p>"
                        f"<p><strong>Clinic:</strong> {_xml_esc(addr_s)}</p>"
                        f"<p><strong>Consultation Fee:</strong> Rs. {fee_val:,} (Pay cash at clinic reception)</p>"
                        f'<p><a href="/doctors">Browse all doctors in D.I. Khan</a></p></article></main>'
                    )
                    html = _inject_seo_page(
                        html,
                        title=doc_title,
                        desc=doc_desc,
                        keywords=doc_keywords,
                        canonical_url=doc_url,
                        ssr_inner_html=ssr_body,
                    )
                    return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate"})

                html = _inject_seo_page(
                    html,
                    title="Doctor Profile Not Found | D.I. Khan Care",
                    desc="Browse verified specialist doctors in Dera Ismail Khan on D.I. Khan Care.",
                    keywords="doctors di khan",
                    canonical_url=f"https://dikhancare.io/doctor/{req_slug}",
                    robots="noindex, follow",
                    ssr_inner_html='<main><h1>Doctor Profile</h1><p><a href="/doctors">View all doctors in D.I. Khan</a></p></main>',
                )
                return HTMLResponse(content=html, status_code=404, headers={"Cache-Control": "no-cache, must-revalidate"})

            # Track / Loyalty / Join-Doctor
            if normalized_path == "track" or normalized_path.startswith("track/"):
                html = _inject_seo_page(
                    html,
                    title="D.I. Khan Care — Track Doctor Appointment & Live Queue Token",
                    desc="Track your live doctor appointment queue token in D.I. Khan in real-time. Enter your slip number or mobile number to see current calling token and waiting time.",
                    keywords="d.i. khan care track appointment, track doctor token di khan, live queue tracking di khan",
                    canonical_url="https://dikhancare.io/track",
                    ssr_inner_html='<main><h1>Track Live Clinic Queue Token</h1><p>Check your appointment token slip and real-time calling order in D.I. Khan.</p></main>',
                )
                return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate"})

            if normalized_path == "loyalty" or normalized_path.startswith("loyalty/"):
                return RedirectResponse(url="https://dikhancare.io/", status_code=302)

            if normalized_path in ("join-doctor", "join", "doctor-join"):
                html = _inject_seo_page(
                    html,
                    title="Join As Doctor or Clinic Partner — D.I. Khan Care",
                    desc="Partner with D.I. Khan Care to digitize your clinic, manage patient queue tokens, and offer PMDC-verified online bookings in Dera Ismail Khan.",
                    keywords="doctor join di khan care, clinic registration di khan, pmdc doctor registration dera ismail khan",
                    canonical_url="https://dikhancare.io/join-doctor",
                    ssr_inner_html='<main><h1>Join D.I. Khan Care as a Doctor Partner</h1><p>Register your PMDC-verified clinic for online token scheduling.</p></main>',
                )
                return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate"})

            # Specialty Landing Pages '/doctors/{slug}'
            if normalized_path.startswith("doctors/"):
                from xml.sax.saxutils import escape as _xml_esc
                spec_raw = normalized_path.split("/", 1)[1].strip("/")
                spec_title_name = spec_raw.replace("-", " ").title()
                meta = _SPECIALTY_META.get(spec_raw, {})
                spec_title = meta.get("title", f"Best {spec_title_name} in Dera Ismail Khan — Book Online | D.I. Khan Care")
                spec_desc = meta.get("desc", f"Find and book online appointments with verified {spec_title_name} doctors in Dera Ismail Khan.")
                spec_keywords = meta.get("keywords", f"{spec_title_name.lower()} in dera ismail khan, best {spec_title_name.lower()} di khan")
                spec_url = f"https://dikhancare.io/doctors/{spec_raw}"

                rows = await _fetch_verified_doctors()
                matching_rows = [
                    (d, u) for d, u in rows
                    if spec_raw in _specialty_slugs_for_doctor(str(d.specialty or ""))
                ]
                if matching_rows:
                    doc_links = "".join(
                        f'<li><a href="/doctor/{_doctor_slug(str(u.full_name or ""), str(d.id))}">'
                        f'{_xml_esc(str(u.full_name or ""))} — {_xml_esc(str(d.specialty or ""))}</a> '
                        f'({_xml_esc(str(d.clinic_address or ""))}, Fee Rs. {int(float(d.fee_clinic or 1000))})</li>'
                        for d, u in matching_rows
                    )
                    ssr_body = f"<main><h1>{_xml_esc(spec_title_name)} in Dera Ismail Khan</h1><p>{_xml_esc(spec_desc)}</p><ul>{doc_links}</ul></main>"
                    robots_val = "index, follow, max-image-preview:large, max-snippet:-1, max-video-preview:-1"
                else:
                    ssr_body = (
                        f"<main><h1>{_xml_esc(spec_title_name)} in Dera Ismail Khan</h1>"
                        f'<p>{_xml_esc(spec_desc)}</p><p><a href="/doctors">Browse available specialists in D.I. Khan</a></p></main>'
                    )
                    robots_val = "noindex, follow"

                html = _inject_seo_page(
                    html,
                    title=spec_title,
                    desc=spec_desc,
                    keywords=spec_keywords,
                    canonical_url=spec_url,
                    robots=robots_val,
                    ssr_inner_html=ssr_body,
                )
                return HTMLResponse(content=html, headers={"Cache-Control": "no-cache, must-revalidate"})

            # Any unrecognized path -> noindex + self canonical (prevents false duplicate of '/')
            html = _inject_seo_page(
                html,
                title="D.I. Khan Care — Healthcare Portal",
                desc="Official PMDC-verified doctor appointment portal for Dera Ismail Khan.",
                keywords="d.i. khan care",
                canonical_url=f"https://dikhancare.io/{normalized_path}",
                robots="noindex, follow",
                ssr_inner_html='<main><h1>D.I. Khan Care</h1><p><a href="/">Return Home</a></p></main>',
            )
            return HTMLResponse(content=html, status_code=404, headers={"Cache-Control": "no-cache, must-revalidate"})
        except Exception:
            return FileResponse(index_file, headers={"Cache-Control": "no-cache, must-revalidate"})
else:
    @app.api_route("/", methods=["GET", "HEAD"])
    async def root():
        return {
            "system": settings.PROJECT_NAME,
            "status": "online",
            "version": settings.VERSION,
            "region": "Dera Ismail Khan (D.I. Khan)",
            "docs": "/docs"
        }
