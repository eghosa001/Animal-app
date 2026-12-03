#!/usr/bin/env python3
"""Configure a generated Android runner for private ARM64 client review."""
import pathlib
import re
import sys

android = pathlib.Path(sys.argv[1])
gradle_candidates = [android / "app" / "build.gradle.kts", android / "app" / "build.gradle"]
gradle = next((p for p in gradle_candidates if p.is_file()), None)
if gradle is None:
    raise SystemExit("Generated app Gradle file not found")
text = gradle.read_text()
text, count = re.subn(
    r'(applicationId\s*(?:=\s*)?["\'])com\.anima\.anima_app(?:\.preview)?(["\'])',
    r'\g<1>com.anima.anima_app.preview\2',
    text,
)
if count != 1:
    raise SystemExit("Unexpected generated Android application ID")
gradle.write_text(text)

manifest = android / "app" / "src" / "main" / "AndroidManifest.xml"
text = manifest.read_text()
text, count = re.subn(r'android:label="[^"]+"', 'android:label="FAUNEX Preview"', text, count=1)
if count != 1:
    raise SystemExit("Generated application label not found")
if 'android.permission.INTERNET' not in text:
    text, count = re.subn(
        r'(\s*<application\b)',
        r'\n    <uses-permission android:name="android.permission.INTERNET" />\1',
        text,
        count=1,
    )
    if count != 1:
        raise SystemExit("Generated application element not found")
manifest.write_text(text)
