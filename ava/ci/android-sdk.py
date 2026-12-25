"""Build Ava with Android SDK tools when Gradle is unavailable (Linux CI)."""
from pathlib import Path
import base64
import os
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile


def config():
    gradle = Path('android/build.gradle').read_text()
    def value(name):
        m = re.search(r"(?m)^\s*" + name + r"\s+['\"]?([\w.]+)", gradle)
        if not m:
            raise ValueError('Missing Android setting ' + name)
        return m[1]
    return {name: value(name) for name in (
        'applicationId', 'compileSdk', 'minSdk', 'targetSdk', 'versionCode', 'versionName')}


def manifest(settings, debug):
    ns = 'http://schemas.android.com/apk/res/android'
    ET.register_namespace('android', ns)
    root = ET.parse('android/src/main/AndroidManifest.xml').getroot()
    root.set('package', settings['applicationId'])
    for key in ['versionCode', 'versionName']:
        root.set(f'{{{ns}}}{key}', settings[key])
    sdk = ET.Element('uses-sdk')
    for key in ['minSdk', 'targetSdk']:
        sdk.set(f'{{{ns}}}{key}Version', settings[key])
    root.insert(0, sdk)
    root.find('application').set(f'{{{ns}}}debuggable', str(debug).lower())
    return ET.tostring(root, encoding='utf-8', xml_declaration=True)


def run(*args):
    print('Running', Path(args[0]).name, flush=True)
    subprocess.run(args, check=True)


def build(variant, tmp):
    debug = variant == 'debug'
    cfg = config()
    sdk = Path(os.environ['ANDROID_HOME'])
    tools = sdk / 'build-tools/35.0.0'
    android = sdk / 'platforms' / ('android-' + cfg['compileSdk']) / 'android.jar'
    src = Path('android/src/main')
    for d in ['generated', 'classes', 'dex']:
        (tmp / d).mkdir()
    xml = tmp / 'AndroidManifest.xml'
    xml.write_bytes(manifest(cfg, debug))
    resources = tmp / 'res.zip'
    apk = tmp / 'unsigned.apk'
    run(tools / 'aapt2', 'compile', '--dir', src / 'res', '-o', resources)
    run(tools / 'aapt2', 'link', '-I', android, '--manifest', xml, '-A', 'web',
        '--java', tmp / 'generated', '-o', apk, resources)
    java = list((src / 'java').rglob('*.java')) + list((tmp / 'generated').rglob('*.java'))
    run('javac', '-encoding', 'UTF-8', '--release', '8', '-classpath',
        android, '-d', tmp / 'classes', *java)
    run(tools / 'd8', '--' + variant, '--min-api', cfg['minSdk'], '--lib', android,
        '--output', tmp / 'dex', *(tmp / 'classes').rglob('*.class'))
    with zipfile.ZipFile(apk, 'a') as archive:
        for dex in (tmp / 'dex').glob('classes*.dex'):
            archive.write(dex, dex.name)
        expected = {'classes.dex', 'AndroidManifest.xml', 'resources.arsc',
                    'assets/index.html', 'assets/tinyasr.wasm',
                    'assets/worker/bergamot-translator-worker.wasm'}
        missing = expected.difference(archive.namelist())
        if missing:
            raise RuntimeError(f'Missing APK contents: {missing}')
    aligned = tmp / 'aligned.apk'
    run(tools / 'zipalign', '-f', '4', apk, aligned)
    key = tmp / 'signing.jks'
    if not debug and os.environ.get('SIGNING_KEY'):
        key.write_bytes(base64.b64decode(os.environ['SIGNING_KEY']))
        alias = os.environ['KEY_ALIAS']
        if not alias or not os.environ['KEY_PASSWORD'] or not os.environ['STORE_PASSWORD']:
            raise RuntimeError('Incomplete release signing configuration')
    else:
        print('::warning::Temporary Android signing key. Updates require the same key.')
        alias = 'androiddebugkey'
        os.environ['STORE_PASSWORD'] = os.environ['KEY_PASSWORD'] = 'android'
        run('keytool', '-genkeypair', '-keystore', key, '-storetype', 'JKS',
            '-alias', alias, '-storepass:env', 'STORE_PASSWORD', '-keypass:env', 'KEY_PASSWORD',
            '-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000', '-dname', 'CN=Android Debug')
    signed = tmp / 'Ava.apk'
    run(tools / 'apksigner', 'sign', '--ks', key, '--ks-key-alias', alias,
        '--ks-pass', 'env:STORE_PASSWORD', '--key-pass', 'env:KEY_PASSWORD', '--out', signed, aligned)
    run(tools / 'apksigner', 'verify', '--verbose', signed)
    run(tools / 'zipalign', '-c', '4', signed)
    out = Path('android/build/outputs/apk') / variant
    out.mkdir(parents=True, exist_ok=True)
    (out / 'Ava.apk').write_bytes(signed.read_bytes())


if __name__ == '__main__':
    variant = sys.argv[1]
    if variant not in ('release', 'debug'):
        raise ValueError(variant)
    with tempfile.TemporaryDirectory() as folder:
        build(variant, Path(folder))
