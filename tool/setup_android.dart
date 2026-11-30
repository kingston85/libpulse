// Adds the Facebook Login settings to the Android project.
// Run once, AFTER `flutter create --platforms=android .`:
//   dart run tool/setup_android.dart <FACEBOOK_APP_ID> <CLIENT_TOKEN>
import 'dart:io';

void main(List<String> args) {
  if (args.length != 2) {
    stderr.writeln('Usage: dart run tool/setup_android.dart <FACEBOOK_APP_ID> <CLIENT_TOKEN>');
    exit(64);
  }
  final appId = args[0], token = args[1];

  final values = Directory('android/app/src/main/res/values');
  if (!values.existsSync()) {
    stderr.writeln('android/ not found. Run: flutter create --platforms=android .');
    exit(1);
  }
  File('${values.path}/facebook.xml').writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="facebook_app_id">$appId</string>
    <string name="fb_login_protocol_scheme">fb$appId</string>
    <string name="facebook_client_token">$token</string>
</resources>
''');

  final manifest = File('android/app/src/main/AndroidManifest.xml');
  var xml = manifest.readAsStringSync();
  if (!xml.contains('android.permission.INTERNET')) {
    xml = xml.replaceFirst(RegExp(r'<application'), '<uses-permission android:name="android.permission.INTERNET"/>\n    <application');
  }
  if (!xml.contains('com.facebook.sdk.ApplicationId')) {
    const fb = '''
        <meta-data android:name="com.facebook.sdk.ApplicationId" android:value="@string/facebook_app_id"/>
        <meta-data android:name="com.facebook.sdk.ClientToken" android:value="@string/facebook_client_token"/>
        <activity android:name="com.facebook.FacebookActivity"
            android:configChanges="keyboard|keyboardHidden|screenLayout|screenSize|orientation"
            android:label="@string/app_name" />
        <activity android:name="com.facebook.CustomTabActivity" android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="@string/fb_login_protocol_scheme" />
            </intent-filter>
        </activity>
''';
    xml = xml.replaceFirst('</application>', '$fb    </application>');
  }
  if (!xml.contains('<queries>') ) {
    xml = xml.replaceFirst('</manifest>', '''    <queries>
        <provider android:authorities="com.facebook.katana.provider.PlatformProvider" />
    </queries>
</manifest>''');
  } else if (!xml.contains('com.facebook.katana')) {
    xml = xml.replaceFirst('<queries>', '<queries>\n        <provider android:authorities="com.facebook.katana.provider.PlatformProvider" />');
  }
  manifest.writeAsStringSync(xml);

  // Facebook SDK needs minSdk 21 or higher.
  for (final name in ['android/app/build.gradle.kts', 'android/app/build.gradle']) {
    final f = File(name);
    if (!f.existsSync()) continue;
    var g = f.readAsStringSync();
    g = g.replaceAll('minSdk = flutter.minSdkVersion', 'minSdk = 23').replaceAll('minSdkVersion flutter.minSdkVersion', 'minSdkVersion 23');
    f.writeAsStringSync(g);
  }
  // flutter_facebook_auth compiles Java for 11 and Kotlin for 17; Gradle refuses
  // that mix by default. A warning is enough here (the code runs fine on Android).
  final props = File('android/gradle.properties');
  if (props.existsSync()) {
    var p = props.readAsStringSync();
    if (!p.contains('kotlin.jvm.target.validation.mode')) {
      p = '${p.trimRight()}\nkotlin.jvm.target.validation.mode=warning\n';
      props.writeAsStringSync(p);
    }
  }

  // string resource app_name, used by the FacebookActivity label
  final strings = File('${values.path}/strings.xml');
  if (!strings.existsSync()) {
    strings.writeAsStringSync('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <string name="app_name">LibPulse</string>\n</resources>\n');
  }
  stdout.writeln('Facebook settings added. Now run: flutter pub get && flutter run');
}
