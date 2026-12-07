#!/usr/bin/env python3
"""CI me `flutter create --platforms=android .` ke baad chalta hai.
Manifest me permissions + veloure://login-callback deep link + app name, aur minSdk 21 set karta hai."""
import re, sys, pathlib

manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
if not manifest.exists():
    sys.exit("AndroidManifest.xml nahi mila (pehle flutter create chalao)")
s = manifest.read_text()

perms = [
    '<uses-permission android:name="android.permission.INTERNET"/>',
    '<uses-permission android:name="android.permission.CAMERA"/>',
    '<uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>',
    '<uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>',
    '<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>',
    '<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>',
    '<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>',
]
queries = (
    '<queries>\n'
    '        <intent><action android:name="android.intent.action.VIEW"/><data android:scheme="https"/></intent>\n'
    '        <intent><action android:name="android.intent.action.PROCESS_TEXT"/><data android:mimeType="text/plain"/></intent>\n'
    '    </queries>'
)
if "android.permission.INTERNET" not in s:
    s = s.replace("<application", "\n    ".join(perms) + "\n    " + queries + "\n    <application", 1)

# app ka naam
s = re.sub(r'android:label="[^"]*"', 'android:label="Veloure"', s, count=1)

# deep link: veloure://login-callback/
intent = '''
            <intent-filter>
                <action android:name="android.intent.action.VIEW"/>
                <category android:name="android.intent.category.DEFAULT"/>
                <category android:name="android.intent.category.BROWSABLE"/>
                <data android:scheme="veloure" android:host="login-callback"/>
            </intent-filter>
'''
if 'android:host="login-callback"' not in s:
    s = s.replace("</activity>", intent + "        </activity>", 1)

# supabase_flutter link khud sambhalta hai, Flutter ka default deep-link router ko band karo
meta = '<meta-data android:name="flutter_deeplinking_enabled" android:value="false"/>'
if "flutter_deeplinking_enabled" not in s:
    s = s.replace("</activity>", "            " + meta + "\n        </activity>", 1)

manifest.write_text(s)

for name in ("android/app/build.gradle", "android/app/build.gradle.kts"):
    g = pathlib.Path(name)
    if g.exists():
        t = g.read_text()
        t = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 21", t)
        t = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 21", t)
        g.write_text(t)

print("android patch ok")
