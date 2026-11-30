"""Reject unsafe VPS staging configuration before a deployment.

Does not print credential values or require third-party Python packages.
Running with --template checks the committed example's required keys only.
"""
import argparse
import re
from pathlib import Path

REQUIRED = (
    "ANIMA_DOMAIN",
    "DJANGO_SECRET_KEY",
    "ANIMA_DB_PASSWORD",
    "ANIMA_DB_NAME",
    "ANIMA_DB_USER",
    "MEDIA_STORAGE_BACKEND",
    "STREAM_UPLOADS_ENABLED",
    "STREAM_PUBLICATION_ENABLED",
)
HOST_RE = re.compile(r"^[a-z0-9](?:[a-z0-9-]*\.)+[a-z]{2,63}$")
IDENT_RE = re.compile(r"^[a-z][a-z0-9_]{0,62}$")
SECRET_RE = re.compile(r"^[0-9a-fA-F]{64,}$")


def parse_env(text):
    values = {}
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            raise ValueError("Invalid env file assignment")
        key, value = line.split("=", 1)
        if not re.fullmatch(r"[A-Z][A-Z0-9_]*", key):
            raise ValueError("Invalid env variable name")
        if key in values:
            raise ValueError("Duplicate env variable name")
        # Unquoted literals keep shell / Docker interpolation semantics clear.
        if value.startswith(("'", '"')) or "\x00" in value:
            raise ValueError("Use plain unquoted values in env file")
        values[key] = value
    return values


def validate(values, *, template=False):
    problems = []
    missing = sorted(set(REQUIRED) - set(values))
    if missing:
        problems.append("Missing required keys: " + ", ".join(missing))
    if template:
        return problems

    host = values.get("ANIMA_DOMAIN", "").strip().lower()
    if not HOST_RE.fullmatch(host) or host.endswith((".invalid", ".example", ".test", ".localhost")):
        problems.append("ANIMA_DOMAIN must be a real public DNS hostname")
    for key in ("DJANGO_SECRET_KEY", "ANIMA_DB_PASSWORD"):
        if not SECRET_RE.fullmatch(values.get(key, "")):
            problems.append(key + " must contain at least 64 random hex characters")
    if values.get("DJANGO_SECRET_KEY") == values.get("ANIMA_DB_PASSWORD"):
        problems.append("Django and database secrets must be distinct")
    for key in ("ANIMA_DB_NAME", "ANIMA_DB_USER"):
        if not IDENT_RE.fullmatch(values.get(key, "")):
            problems.append(key + " must be a simple lowercase SQL identifier")
    if values.get("MEDIA_STORAGE_BACKEND") != "r2":
        problems.append("VPS must use private R2-style object storage, never local uploads")
    for key in ("STREAM_UPLOADS_ENABLED", "STREAM_PUBLICATION_ENABLED"):
        if values.get(key, "").lower() != "false":
            problems.append(key + " requires a separate reviewed media launch procedure")
    media = (
        "R2_ENDPOINT_URL", "R2_ACCESS_KEY_ID", "R2_SECRET_ACCESS_KEY",
        "R2_BUCKET_PHOTOS", "R2_BUCKET_EVIDENCE",
    )
    filled = [k for k in media if values.get(k, "").strip()]
    if filled and len(filled) != len(media):
        problems.append("R2 credentials and both private bucket names must be set together")
    if len(filled) == len(media):
        if not values["R2_ENDPOINT_URL"].startswith("https://"):
            problems.append("R2_ENDPOINT_URL must use HTTPS")
        if values["R2_BUCKET_PHOTOS"] == values["R2_BUCKET_EVIDENCE"]:
            problems.append("Photos and private evidence must use separate buckets")
    mail = ("EMAIL_HOST", "EMAIL_HOST_USER", "EMAIL_HOST_PASSWORD", "DEFAULT_FROM_EMAIL")
    has_mail = any(values.get(k) and "example.invalid" not in values.get(k, "") for k in mail)
    if has_mail and not all(values.get(k) and "example.invalid" not in values.get(k, "") for k in mail):
        problems.append("Incomplete authenticated SMTP configuration")
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--template", action="store_true")
    options = parser.parse_args()
    try:
        data = parse_env(options.file.read_text(encoding="utf-8"))
        problems = validate(data, template=options.template)
    except (OSError, ValueError) as exc:
        raise SystemExit("Invalid VPS configuration file: " + str(exc)) from None
    if problems:
        for problem in problems:
            print("Configuration error:", problem)
        raise SystemExit(1)
    if not options.template:
        if not data.get("R2_ENDPOINT_URL"):
            print("Warning: private photo/evidence uploads are not ready without R2")
        if not data.get("EMAIL_HOST"):
            print("Warning: SMTP is not configured; email verification cannot be used")
    print("VPS configuration structure validated; this does not verify external services")


if __name__ == "__main__":
    main()
