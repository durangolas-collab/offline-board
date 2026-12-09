#!/usr/bin/env python3
"""Гарантирует наличие <queries> в AndroidManifest.xml после flutter create."""
from pathlib import Path

MANIFEST = Path("android/app/src/main/AndroidManifest.xml")
BLOCK = """    <queries>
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
    </queries>
"""

if not MANIFEST.exists():
    raise SystemExit("AndroidManifest.xml не найден")

text = MANIFEST.read_text(encoding="utf-8")
if "<queries>" in text:
    print("queries уже присутствуют")
else:
    marker = '<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
    if marker not in text:
        raise SystemExit("Не найден корневой тег <manifest>")
    text = text.replace(marker, marker + "\n\n" + BLOCK, 1)
    MANIFEST.write_text(text, encoding="utf-8")
    print("queries добавлены")
