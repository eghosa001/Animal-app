"""Django settings for the independent Anima Platform backend."""
import os
import re
from datetime import timedelta
from pathlib import Path

import dj_database_url

BASE_DIR = Path(__file__).resolve().parent.parent
DEBUG = os.getenv("DJANGO_DEBUG", "false").lower() == "true"
# DEMO_MODE cannot run in deployed/production settings, even if misconfigured.
ANIMA_DEMO_MODE_REQUESTED = os.getenv("ANIMA_DEMO_MODE", "false").lower() == "true"
if ANIMA_DEMO_MODE_REQUESTED and not DEBUG:
    raise RuntimeError("ANIMA_DEMO_MODE is forbidden when DJANGO_DEBUG is false")
ANIMA_DEMO_MODE = DEBUG and ANIMA_DEMO_MODE_REQUESTED

SECRET_KEY = os.getenv("DJANGO_SECRET_KEY")
if not SECRET_KEY:
    if not DEBUG:
        raise RuntimeError("DJANGO_SECRET_KEY must be configured when DEBUG is false")
    SECRET_KEY = "unsafe-local-only-development-key-change-before-deploy"
ALLOWED_HOSTS = [h.strip() for h in os.getenv("DJANGO_ALLOWED_HOSTS", "localhost,127.0.0.1").split(",") if h.strip()]

INSTALLED_APPS = [
    "config.apps.SecureAdminConfig",
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "rest_framework",
    "rest_framework_simplejwt.token_blacklist",
    "django_otp",
    "django_otp.plugins.otp_totp",
    "django_otp.plugins.otp_static",
    "modules.accounts",
    "modules.catalog",
    "modules.listings",
    "modules.chats.apps.ChatsConfig",
    "modules.safety.apps.SafetyConfig",
    "modules.offers.apps.OffersConfig",
    "modules.orders.apps.OrdersConfig",
    "modules.social.apps.SocialConfig",
    "modules.media.apps.MediaConfig",
]
MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django_otp.middleware.OTPMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]
ROOT_URLCONF = "config.urls"
TEMPLATES = [{
    "BACKEND": "django.template.backends.django.DjangoTemplates",
    "DIRS": [BASE_DIR / "templates"],
    "APP_DIRS": True,
    "OPTIONS": {"context_processors": [
        "django.template.context_processors.debug",
        "django.template.context_processors.request",
        "django.contrib.auth.context_processors.auth",
        "django.contrib.messages.context_processors.messages",
    ]},
}]
WSGI_APPLICATION = "config.wsgi.application"
ASGI_APPLICATION = "config.asgi.application"

database_url = os.getenv("DATABASE_URL")
if not database_url and not DEBUG:
    raise RuntimeError("DATABASE_URL is required outside local development")
DATABASES = {
    "default": dj_database_url.parse(
        database_url or f"sqlite:///{BASE_DIR / 'db.sqlite3'}",
        conn_max_age=60 if database_url else 0,
        conn_health_checks=True,
    )
}
AUTH_USER_MODEL = "accounts.User"
AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation.UserAttributeSimilarityValidator"},
    {"NAME": "django.contrib.auth.password_validation.MinimumLengthValidator", "OPTIONS": {"min_length": 10}},
    {"NAME": "django.contrib.auth.password_validation.CommonPasswordValidator"},
    {"NAME": "django.contrib.auth.password_validation.NumericPasswordValidator"},
]
REST_FRAMEWORK = {
    "DEFAULT_AUTHENTICATION_CLASSES": ("modules.accounts.authentication.CustomerJWTAuthentication",),
    "DEFAULT_PERMISSION_CLASSES": ("rest_framework.permissions.IsAuthenticated",),
    "DEFAULT_PAGINATION_CLASS": "rest_framework.pagination.PageNumberPagination",
    "PAGE_SIZE": 20,
    "DEFAULT_THROTTLE_CLASSES": (
        "rest_framework.throttling.AnonRateThrottle",
        "rest_framework.throttling.UserRateThrottle",
    ),
    "DEFAULT_THROTTLE_RATES": {
        "anon": "30/minute",
        "user": "120/minute",
        "auth_login": "10/minute",
        "auth_refresh": "30/minute",
        "auth_register": "5/hour",
        "auth_verify": "12/hour",
        "auth_resend": "5/hour",
        "auth_password_request": "5/hour",
        "auth_password_confirm": "12/hour",
        "auth_logout_all": "5/hour",
        "chat_start": "15/hour",
        "chat_send": "30/minute",
        "chat_read": "60/minute",
        "chat_socket_ticket": "20/minute",
        "video_reaction": "40/minute",
        "creator_follow": "30/hour",
        "video_comment": "10/hour",
        "safety_block": "30/hour",
        "safety_report": "10/hour",
        "offer_create": "12/hour",
        "offer_decide": "30/hour",
        "order_intent_create": "8/hour",
        "order_intent_cancel": "8/hour",
    },
}
# Redis fanout is required for multiple API/WebSocket workers in production.
CHANNEL_LAYERS = {
    "default": (
        {"BACKEND": "channels_redis.core.RedisChannelLayer", "CONFIG": {
            "hosts": [os.environ["REDIS_URL"]],
            "prefix": "anima-chat-v1",
        }} if os.getenv("REDIS_URL") else
        {"BACKEND": "channels.layers.InMemoryChannelLayer"}
    )
}

# Shared Redis throttling is mandatory outside debug. In-process cache is
# intentionally restricted to single-developer local runs.
redis_url = os.getenv("REDIS_URL")
if redis_url:
    CACHES = {
        "default": {
            "BACKEND": "django.core.cache.backends.redis.RedisCache",
            "LOCATION": redis_url,
            "KEY_PREFIX": "anima-auth-v1",
        }
    }
elif DEBUG:
    CACHES = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache"}}
else:
    raise RuntimeError("REDIS_URL must be configured for shared API throttling in production")

SIMPLE_JWT = {
    "ACCESS_TOKEN_LIFETIME": timedelta(minutes=15),
    "REFRESH_TOKEN_LIFETIME": timedelta(days=7),
    "ROTATE_REFRESH_TOKENS": True,
    "BLACKLIST_AFTER_ROTATION": True,
    "AUTH_HEADER_TYPES": ("Bearer",),
    "CHECK_REVOKE_TOKEN": True,
}
LANGUAGE_CODE = "en-us"
TIME_ZONE = "UTC"
USE_I18N = True
USE_TZ = True
STATIC_URL = "static/"
STATIC_ROOT = BASE_DIR / "staticfiles"
STATICFILES_DIRS = [BASE_DIR / "web_static"]
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"
EMAIL_BACKEND = (
    "django.core.mail.backends.console.EmailBackend" if DEBUG
    else os.getenv("DJANGO_EMAIL_BACKEND", "django.core.mail.backends.smtp.EmailBackend")
)
DEFAULT_FROM_EMAIL = os.getenv("DEFAULT_FROM_EMAIL", "no-reply@example.invalid")
EMAIL_HOST = os.getenv("EMAIL_HOST", "localhost")
EMAIL_PORT = int(os.getenv("EMAIL_PORT", "587"))
EMAIL_HOST_USER = os.getenv("EMAIL_HOST_USER", "")
EMAIL_HOST_PASSWORD = os.getenv("EMAIL_HOST_PASSWORD", "")
EMAIL_USE_TLS = os.getenv("EMAIL_USE_TLS", "true").lower() == "true"
SECURE_CONTENT_TYPE_NOSNIFF = True
SESSION_COOKIE_HTTPONLY = True
CSRF_COOKIE_HTTPONLY = True
if not DEBUG:
    SESSION_COOKIE_SECURE = True
    CSRF_COOKIE_SECURE = True
    SECURE_HSTS_SECONDS = 60
    SECURE_HSTS_INCLUDE_SUBDOMAINS = False
    SECURE_SSL_REDIRECT = os.getenv("DJANGO_HTTPS_REDIRECT", "true").lower() == "true"
    CSRF_TRUSTED_ORIGINS = [v.strip() for v in os.getenv("DJANGO_CSRF_TRUSTED_ORIGINS", "").split(",") if v.strip()]
    # Trust HTTPS metadata ONLY when the API is network-isolated behind Caddy.
    # Never set on a service that can be called directly from the internet.
    if os.getenv("DJANGO_TRUST_PROXY_SSL", "false").lower() == "true":
        SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
        # Caddy overwrites the client's forwarded-proto; it is the sole trusted
        # upstream hop for throttle IP extraction in the isolated VPS stack.
        REST_FRAMEWORK["NUM_PROXIES"] = 1

# Only a trusted Cloudflare Stream host can serve public moderated clips.
# Leaving this unset intentionally disables the feed while video uploads are built.
VIDEO_DELIVERY_HOST = os.getenv("VIDEO_DELIVERY_HOST", "").strip().lower()
if VIDEO_DELIVERY_HOST and not re.fullmatch(
    r"(?:customer-[a-z0-9-]+\.cloudflarestream\.com|videodelivery\.net)",
    VIDEO_DELIVERY_HOST,
):
    raise RuntimeError("VIDEO_DELIVERY_HOST must be a Cloudflare Stream delivery domain")

# Signed private Stream upload tickets are disabled until operator credentials,
# data-protection/rights policy and Stream processing callbacks are provisioned.
STREAM_UPLOADS_ENABLED = os.getenv("STREAM_UPLOADS_ENABLED", "false").lower() == "true"
STREAM_ACCOUNT_ID = os.getenv("STREAM_ACCOUNT_ID", "").strip()
STREAM_API_TOKEN = os.getenv("STREAM_API_TOKEN", "").strip()
STREAM_WEBHOOK_SECRET = os.getenv("STREAM_WEBHOOK_SECRET", "").strip()
if STREAM_UPLOADS_ENABLED and not (
    re.fullmatch(r"[a-fA-F0-9]{32}", STREAM_ACCOUNT_ID)
    and STREAM_API_TOKEN and STREAM_WEBHOOK_SECRET and VIDEO_DELIVERY_HOST
):
    raise RuntimeError("Stream upload configuration is incomplete")
# A separate explicit operator gate prevents a configured upload service from
# accidentally making videos public before the moderation queue is ready.
STREAM_PUBLICATION_ENABLED = os.getenv("STREAM_PUBLICATION_ENABLED", "false").lower() == "true"
if STREAM_PUBLICATION_ENABLED and not (
    re.fullmatch(r"[a-fA-F0-9]{32}", STREAM_ACCOUNT_ID)
    and STREAM_API_TOKEN and VIDEO_DELIVERY_HOST
):
    raise RuntimeError("Stream publication configuration is incomplete")
REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]["video_ticket"] = "4/hour"

# No live commerce integration exists during M0.
PAYMENTS_ENABLED = False

# All uploaded images are stored in PRIVATE buckets. Filesystem is debug-only.
MEDIA_STORAGE_BACKEND = os.getenv("MEDIA_STORAGE_BACKEND", "local" if DEBUG else "r2")
PRIVATE_MEDIA_ROOT = Path(os.getenv("PRIVATE_MEDIA_ROOT", str(BASE_DIR.parent / ".anima-private-media")))
R2_ENDPOINT_URL = os.getenv("R2_ENDPOINT_URL", "")
R2_ACCESS_KEY_ID = os.getenv("R2_ACCESS_KEY_ID", "")
R2_SECRET_ACCESS_KEY = os.getenv("R2_SECRET_ACCESS_KEY", "")
R2_BUCKET_PHOTOS = os.getenv("R2_BUCKET_PHOTOS", "")
R2_BUCKET_EVIDENCE = os.getenv("R2_BUCKET_EVIDENCE", "")
FILE_UPLOAD_MAX_MEMORY_SIZE = 2 * 1024 * 1024
DATA_UPLOAD_MAX_MEMORY_SIZE = 1 * 1024 * 1024
REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]["media_upload"] = "20/hour"

# Staff Admin and review actions require a verified OTP session.
OTP_TOTP_ISSUER = "Anima Staff"
OTP_TOTP_SYNC = False
