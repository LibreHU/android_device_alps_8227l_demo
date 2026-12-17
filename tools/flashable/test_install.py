#!/usr/bin/env python3
"""Exercise the TWRP installer on synthetic files only, including b16 tool differences."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent


def main(root):
    def write(path, data):
        (root / path).write_bytes(data)

    def stub(command, script):
        dest = root / 'bin' / command
        dest.write_text('#!/bin/sh\n' + script + '\n')
        dest.chmod(0o755)

    for name in ['bin', 'parts', 'vendor/lib/soundfx', 'viper', 'jancar', 'home/LibreHU']:
        (root / name).mkdir(parents=True)
    write('home/LibreHU/keep-vendor-apps', b'')
    real_dd = shutil.which('dd')
    stub('dd', 'case "$*" in *conv=*) exit 1;; esac\nexec %s "$@"' % real_dd)
    stub('toybox', '[ "$1" = dd ] || exit 1\nshift\nexec %s "$@"' % real_dd)
    stub('unzip', """case "$*" in *'*'*) exit 0;; esac
exec %s "$@" """ % shutil.which('unzip'))
    stub('awk', """case "$*" in *'exit !('*) exit 2;; esac
exec %s "$@" """ % shutil.which('awk'))
    env = dict(os.environ, PATH=str(root / 'bin') + ':' + os.environ['PATH'],
               L8_TEST='1', L8_BYNAME=str(root / 'parts'), L8_SDCARD=str(root / 'home'),
               L8_TMP=str(root), L8_VENMNT=str(root / 'vendor'), L8_JANMNT=str(root / 'jancar'),
               L8_TWRP='8227L-b15-test')
    system = b'x' * (1 << 20) + b'end!'
    driver = b'synthetic armv7a audio driver'
    lib = 'libv4a_re_armeabi-v7a.so'
    write('viper/' + lib, driver)
    write('viper/SHA256SUMS', (hashlib.sha256(driver).hexdigest() + '  ' + lib + '\n').encode())
    for name in ['version', 'SOURCE', 'LICENSE']:
        write('viper/' + name, b'test\n')
    installed = root / 'vendor/lib/soundfx/libv4a_re.so'
    write('system', system)
    write('boot', b'ANDROID!boot')
    write('twrp.img', b'ANDROID!twrp')
    write('twrp.version', b'8227L-b16-test\n')
    write('twrp.build', b'16\n')
    subprocess.run([sys.executable, str(HERE.parent / 'make_flashable_zip.py'), 'system',
                    'boot', 'test.zip', '--twrp', '.', '--chunk-mib', '1',
                    '--viper', 'viper', '--lineage-version', '17.1'], cwd=root, check=True)

    def run(name, size, message, success=False):
        before = {'ANDROID': b'a' * size, 'BOOTIMG': b'b' * 4096, 'RECOVERY': b'r' * 4096}
        for part, data in before.items():
            write('parts/' + part, data)
        result = subprocess.run(['sh', str(HERE / 'update-binary.sh'), '3', '1', name],
                                cwd=root, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        output = result.stdout.decode()
        assert (result.returncode == 0) == success and message in output, output
        for part, data in before.items():
            expected = data
            if success:
                payload = {'ANDROID': system, 'BOOTIMG': b'ANDROID!boot', 'RECOVERY': b'ANDROID!twrp'}[part]
                expected = payload + data[len(payload):]
            assert (root / 'parts' / part).read_bytes() == expected, part

    run('test.zip', len(system), 'recovery: TWRP', True)
    assert installed.read_bytes() == driver
    installed.write_bytes(b'keep this driver')
    write('home/LibreHU/no-viper', b'')
    run('test.zip', len(system), 'no-viper', True)
    (root / 'home/LibreHU/no-viper').unlink()
    assert installed.read_bytes() == b'keep this driver'
    run('test.zip', len(system) - 1, 'larger than the partition')
    with zipfile.ZipFile(root / 'test.zip') as src, zipfile.ZipFile(root / 'bad.zip', 'w') as dst:
        for name in src.namelist():
            if name != 'info/system.size':
                dst.writestr(name, src.read(name))
    run('bad.zip', len(system), 'missing or unreadable')
    assert installed.read_bytes() == b'keep this driver'
    print('Exact fit, ViPER install and opt-out, oversized system and missing metadata: OK')


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        main(Path(tmp))
