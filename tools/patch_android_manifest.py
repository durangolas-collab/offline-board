#!/usr/bin/env python3
"""Гарантирует интернет-разрешение и <queries> в AndroidManifest.xml
после flutter create."""
import re
from pathlib import Path

MANIFEST = Path("android/app/src/main/AndroidManifest.xml")
ROOT = '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
PERMISSION = '    <uses-permission android:name="android.permission.INTERNET" />'
QUERIES = """    <queries>
        <intent>
            <action android:name="android.intent.action.SEND" />
            <data android:mimeType="application/json" />
        </intent>
        <intent>
            <action android:name="android.intent.action.SEND" />
            <data android:mimeType="image/*" />
        </intent>
        <intent>
            <action android:name="android.intent.action.PICK" />
            <data android:mimeType="image/*" />
        </intent>
        <intent>
            <action android:name="android.intent.action.GET_CONTENT" />
            <data android:mimeType="*/*" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="http" />
        </intent>
    </queries>"""

if not MANIFEST.exists():
    raise SystemExit("AndroidManifest.xml не найден")

text = MANIFEST.read_text(encoding="utf-8")

if "android.permission.INTERNET" not in text:
    if ROOT not in text:
        raise SystemExit("Не найден корневой тег <manifest>")
    text = text.replace(ROOT, ROOT + "\n" + PERMISSION, 1)

if "<queries>" in text:
    text = re.sub(r"<queries>.*?</queries>", QUERIES, text, count=1, flags=re.S)
elif "    <application" in text:
    text = text.replace("    <application", QUERIES + "\n\n    <application", 1)
else:
    text = text.replace(ROOT, ROOT + "\n" + QUERIES, 1)

MANIFEST.write_text(text, encoding="utf-8")
print("AndroidManifest.xml: интернет и queries в порядке")
