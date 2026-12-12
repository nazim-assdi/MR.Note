from pathlib import Path
import re

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]


def patch_gradle(path: Path) -> None:
    text = path.read_text(encoding='utf-8')
    if path.name.endswith('.kts'):
        text = re.sub(r'compileSdk\s*=\s*flutter\.compileSdkVersion', 'compileSdk = 37', text)
        text = re.sub(r'compileSdk\s*=\s*\d+', 'compileSdk = 37', text)
        text = re.sub(r'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = 24', text)
        if 'isCoreLibraryDesugaringEnabled' not in text:
            text = re.sub(
                r'(compileOptions\s*\{)',
                r'\1\n        isCoreLibraryDesugaringEnabled = true',
                text,
                count=1,
            )
        if 'multiDexEnabled' not in text:
            text = re.sub(
                r'(defaultConfig\s*\{)',
                r'\1\n        multiDexEnabled = true',
                text,
                count=1,
            )
        if 'coreLibraryDesugaring(' not in text:
            if re.search(r'dependencies\s*\{', text):
                text = re.sub(
                    r'(dependencies\s*\{)',
                    r'\1\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
                    text,
                    count=1,
                )
            else:
                text += '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    else:
        text = re.sub(r'compileSdk\s+flutter\.compileSdkVersion', 'compileSdk 37', text)
        text = re.sub(r'compileSdk\s+\d+', 'compileSdk 37', text)
        text = re.sub(r'minSdkVersion\s+flutter\.minSdkVersion', 'minSdkVersion 24', text)
        if 'coreLibraryDesugaringEnabled' not in text:
            text = re.sub(
                r'(compileOptions\s*\{)',
                r'\1\n        coreLibraryDesugaringEnabled true',
                text,
                count=1,
            )
        if 'multiDexEnabled' not in text:
            text = re.sub(r'(defaultConfig\s*\{)', r'\1\n        multiDexEnabled true', text, count=1)
        if 'coreLibraryDesugaring ' not in text:
            if re.search(r'dependencies\s*\{', text):
                text = re.sub(r'(dependencies\s*\{)', r"\1\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'", text, count=1)
            else:
                text += "\n\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    path.write_text(text, encoding='utf-8')


def patch_manifest(path: Path) -> None:
    text = path.read_text(encoding='utf-8')
    permission = '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />'
    if 'android.permission.RECEIVE_BOOT_COMPLETED' not in text:
        text = text.replace('<application', permission + '\n    <application', 1)
    if 'ScheduledNotificationReceiver' not in text:
        receivers = '''
        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver
            android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
'''
        text = text.replace('</application>', receivers + '    </application>', 1)
    text = text.replace('android:label="${applicationName}"', 'android:label="MR. Note"')
    deep_link = '''        
        <meta-data
            android:name="flutter_deeplinking_enabled"
            android:value="false" />
        <intent-filter>
            <action android:name="android.intent.action.VIEW" />
            <category android:name="android.intent.category.DEFAULT" />
            <category android:name="android.intent.category.BROWSABLE" />
            <data android:scheme="mrnote" android:host="login-callback" />
        </intent-filter>
'''
    if 'android:scheme="mrnote"' not in text:
        text = text.replace('</activity>', deep_link + '    </activity>', 1)
    elif 'flutter_deeplinking_enabled' not in text:
        text = text.replace('</activity>', '''        <meta-data
            android:name="flutter_deeplinking_enabled"
            android:value="false" />
    </activity>''', 1)
    path.write_text(text, encoding='utf-8')


def create_launcher_icons() -> None:
    source = Image.open(ROOT / 'assets' / 'mr_note.png').convert('RGBA')
    sizes = {
        'mipmap-mdpi': 48,
        'mipmap-hdpi': 72,
        'mipmap-xhdpi': 96,
        'mipmap-xxhdpi': 144,
        'mipmap-xxxhdpi': 192,
    }
    base = ROOT / 'android' / 'app' / 'src' / 'main' / 'res'
    for folder, side in sizes.items():
        target = base / folder
        target.mkdir(parents=True, exist_ok=True)
        source.resize((side, side), Image.Resampling.LANCZOS).save(target / 'ic_launcher.png')
    raw = base / 'raw'
    raw.mkdir(parents=True, exist_ok=True)
    (raw / 'keep.xml').write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@mipmap/ic_launcher" />\n',
        encoding='utf-8',
    )


def main() -> None:
    gradle = ROOT / 'android' / 'app' / 'build.gradle.kts'
    groovy = ROOT / 'android' / 'app' / 'build.gradle'
    if gradle.exists():
        patch_gradle(gradle)
    elif groovy.exists():
        patch_gradle(groovy)
    else:
        raise SystemExit('Could not find Android app Gradle file after flutter create.')
    manifest = ROOT / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml'
    patch_manifest(manifest)
    create_launcher_icons()


if __name__ == '__main__':
    main()
