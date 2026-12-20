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


MAVEN_CENTRAL_MIRROR = 'maven { url = uri("https://maven-central.storage-download.googleapis.com/maven2/") }'


def patch_maven_mirrors() -> None:
    """Prefer Google's Maven Central mirror to avoid shared-runner HTTP 429s."""
    settings = ROOT / 'android' / 'settings.gradle.kts'
    if not settings.exists():
        raise SystemExit('Could not find Android settings.gradle.kts after flutter create.')

    settings_text = settings.read_text(encoding='utf-8')
    if MAVEN_CENTRAL_MIRROR not in settings_text:
        plugin_repositories = re.search(
            r'pluginManagement\s*\{[\s\S]*?\brepositories\s*\{',
            settings_text,
        )
        if not plugin_repositories:
            raise SystemExit('Could not find pluginManagement.repositories in Android settings.')
        insert_at = plugin_repositories.end()
        settings_text = (
            settings_text[:insert_at]
            + '\n        '
            + MAVEN_CENTRAL_MIRROR
            + settings_text[insert_at:]
        )
        settings.write_text(settings_text, encoding='utf-8')

    root_gradle = ROOT / 'android' / 'build.gradle.kts'
    if root_gradle.exists():
        root_text = root_gradle.read_text(encoding='utf-8')
        if MAVEN_CENTRAL_MIRROR not in root_text:
            repositories = re.search(
                r'allprojects\s*\{[\s\S]*?\brepositories\s*\{',
                root_text,
            )
            if not repositories:
                repositories = re.search(r'\brepositories\s*\{', root_text)
            if not repositories:
                raise SystemExit('Could not find repositories block in Android root Gradle file.')
            insert_at = repositories.end()
            root_text = (
                root_text[:insert_at]
                + '\n        '
                + MAVEN_CENTRAL_MIRROR
                + root_text[insert_at:]
            )
            root_gradle.write_text(root_text, encoding='utf-8')


def patch_manifest(path: Path) -> None:
    text = path.read_text(encoding='utf-8')
    permission = '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />'
    if 'android.permission.RECEIVE_BOOT_COMPLETED' not in text:
        text = text.replace('<application', permission + '\n    <application', 1)
    exact_alarm_permission = '    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" />'
    if 'android.permission.SCHEDULE_EXACT_ALARM' not in text:
        text = text.replace('<application', exact_alarm_permission + '\n    <application', 1)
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
    # Flutter's generated Android template may use either the
    # ${applicationName} placeholder or the snake_case project name (mr_note).
    # Always stamp the user-facing launcher label on the application element.
    application = re.search(r'<application\b[^>]*>', text, flags=re.DOTALL)
    if not application:
        raise SystemExit('Could not find the Android <application> element.')
    application_tag = application.group(0)
    label = re.compile(r"""(\bandroid:label\s*=\s*)(?:"[^"]*"|'[^']*')""")
    if label.search(application_tag):
        application_tag = label.sub(r'\1"MR. Note"', application_tag, count=1)
    else:
        application_tag = application_tag[:-1] + ' android:label="MR. Note">'
    text = text[:application.start()] + application_tag + text[application.end():]
    if 'android:label="MR. Note"' not in application_tag:
        raise SystemExit('Failed to set the Android launcher name to MR. Note.')

    # Keep the Android app window resizing above the on-screen keyboard.
    activity = re.search(r'<activity\b[^>]*>', text, flags=re.DOTALL)
    if not activity:
        raise SystemExit('Could not find the Android MainActivity element.')
    activity_tag = activity.group(0)
    soft_input = re.compile(
        r"""(\bandroid:windowSoftInputMode\s*=\s*)(?:"([^"]*)"|'([^']*)')"""
    )
    current_mode = soft_input.search(activity_tag)
    if current_mode:
        mode = current_mode.group(2) or current_mode.group(3) or ''
        flags = [flag for flag in mode.split('|') if flag and flag != 'adjustPan']
        if 'adjustResize' not in flags:
            flags.append('adjustResize')
        activity_tag = soft_input.sub(
            lambda match: match.group(1) + '"' + '|'.join(flags) + '"',
            activity_tag,
            count=1,
        )
    else:
        activity_tag = activity_tag[:-1] + ' android:windowSoftInputMode="adjustResize">'
    text = text[:activity.start()] + activity_tag + text[activity.end():]
    if 'android:windowSoftInputMode="adjustResize"' not in activity_tag:
        raise SystemExit('Failed to enable Android keyboard resize mode.')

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


from pathlib import Path

MAIN_ACTIVITY_KOTLIN = r"""package com.ntech.mr_note

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.ntech.mrnote/alarm_sounds"
    private val pickerRequestCode = 8731
    private var pendingSoundResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickAlarmSound" -> {
                        if (pendingSoundResult != null) {
                            result.error("picker_busy", "The sound picker is already open.", null)
                        } else {
                            openSoundPicker(result)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun openSoundPicker(result: MethodChannel.Result) {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        pendingSoundResult = result
        try {
            startActivityForResult(intent, pickerRequestCode)
        } catch (error: Exception) {
            pendingSoundResult = null
            result.error("sound_picker_unavailable", error.message, null)
        }
    }

    @Deprecated("Deprecated by Android; retained for the document picker result.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickerRequestCode) return
        val callback = pendingSoundResult ?: return
        pendingSoundResult = null
        if (resultCode != Activity.RESULT_OK) {
            callback.success(null)
            return
        }
        val uri: Uri? = data?.data
        if (uri == null) {
            callback.success(null)
            return
        }
        try {
            val flags = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            if (flags != 0) {
                contentResolver.takePersistableUriPermission(uri, flags)
            }
        } catch (_: SecurityException) {
            // The picker may already grant stable access through the provider.
        }
        callback.success(uri.toString())
    }
}
"""

def patch_main_activity() -> None:
    package_dir = (
        ROOT / "android" / "app" / "src" / "main" / "kotlin"
        / "com" / "ntech" / "mr_note"
    )
    package_dir.mkdir(parents=True, exist_ok=True)
    (package_dir / "MainActivity.kt").write_text(
        MAIN_ACTIVITY_KOTLIN,
        encoding="utf-8",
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
    patch_maven_mirrors()
    manifest = ROOT / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml'
    patch_manifest(manifest)
    patch_main_activity()
    create_launcher_icons()


if __name__ == '__main__':
    main()
