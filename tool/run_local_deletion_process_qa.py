#!/usr/bin/env python3
"""Run synthetic process-death QA ONLY on a fresh named simulator/emulator.

Build tool/local_deletion_process_qa_app.dart with dev flavor, FLAVOR=dev and
LIFEAPP_PROCESS_DELETE_QA=true. This driver refuses existing installations and
never clears app data or uninstalls an app. It does NOT support physical devices.
"""
import argparse
import json
import pathlib
import subprocess
import time

PACKAGE = 'com.ymcompany.lifeapp.dev'


def run(*args, check=True):
    return subprocess.run(args, check=check, capture_output=True, text=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('platform', choices=['android', 'ios'])
    parser.add_argument('--device', required=True)
    parser.add_argument('--artifact', type=pathlib.Path, required=True)
    parser.add_argument('--output', type=pathlib.Path, required=True)
    parser.add_argument('--adb', default='adb')
    args = parser.parse_args()
    if not args.artifact.exists():
        raise SystemExit('Missing QA artifact')
    args.output.mkdir(parents=True, exist_ok=True)
    if (args.output / 'verified.json').exists():
        raise SystemExit('Use a new output directory; preserve earlier evidence')
    if args.platform == 'android':
        def adb(*command, check=True):
            return run(args.adb, '-s', args.device, *command, check=check)
        if (not args.device.startswith('emulator-') or
                adb('shell', 'getprop', 'ro.kernel.qemu').stdout.strip() != '1'):
            raise SystemExit('Only an Android emulator is allowed')
        avd = adb('emu', 'avd', 'name').stdout.splitlines()[0]
        if not avd.lower().startswith('lifeapp_'):
            raise SystemExit('Use a dedicated lifeapp_ QA AVD')
        if adb('shell', 'pm', 'path', PACKAGE, check=False).stdout.strip():
            raise SystemExit('Existing app detected: select a fresh QA installation')
        adb('install', str(args.artifact.resolve()))

        def launch():
            adb('shell', 'am', 'start', '-n', PACKAGE + '/com.ymcompany.lifeapp.MainActivity')

        def stop():
            adb('shell', 'am', 'force-stop', PACKAGE)
            if adb('shell', 'pidof', PACKAGE, check=False).stdout.strip():
                raise RuntimeError('Android process did not exit')

        def read_report():
            result = adb('shell', 'run-as', PACKAGE, 'cat',
                         'files/process_deletion_qa/report.json', check=False)
            return json.loads(result.stdout) if result.returncode == 0 else None

        def capture(name):
            result = subprocess.run([args.adb, '-s', args.device, 'exec-out',
                                     'screencap', '-p'], check=True, capture_output=True)
            (args.output / (name + '.png')).write_bytes(result.stdout)
    else:
        inventory = json.loads(run('xcrun', 'simctl', 'list', 'devices', '--json').stdout)
        device = next((d for group in inventory['devices'].values() for d in group
                       if d['udid'] == args.device), None)
        if not device or device['state'] != 'Booted' or not device['name'].startswith('LifeApp '):
            raise SystemExit('Use a booted dedicated LifeApp iOS simulator')
        if run('xcrun', 'simctl', 'get_app_container', args.device, PACKAGE,
               'app', check=False).returncode == 0:
            raise SystemExit('Existing app detected: select a fresh QA installation')
        run('xcrun', 'simctl', 'install', args.device, str(args.artifact.resolve()))
        container = pathlib.Path(run('xcrun', 'simctl', 'get_app_container',
                                     args.device, PACKAGE, 'data').stdout.strip())
        report = container / 'Library/Application Support/process_deletion_qa/report.json'

        def launch():
            run('xcrun', 'simctl', 'launch', args.device, PACKAGE)

        def stop():
            run('xcrun', 'simctl', 'terminate', args.device, PACKAGE)

        def read_report():
            return json.loads(report.read_text()) if report.exists() else None

        def capture(name):
            run('xcrun', 'simctl', 'io', args.device, 'screenshot',
                str(args.output / (name + '.png')))

    def wait_phase(expected):
        deadline = time.monotonic() + 150
        while time.monotonic() < deadline:
            data = read_report()
            if data and data['phase'] == 'failed':
                (args.output / 'failure.json').write_text(json.dumps(data, indent=2))
                raise RuntimeError(data['error'])
            if data and data['phase'] == expected:
                return data
            time.sleep(0.5)
        raise TimeoutError(f'QA did not reach {expected}; inspect app logs')

    try:
        launch()
        requested = wait_phase('requested')
        (args.output / 'requested.json').write_text(json.dumps(requested, indent=2))
        capture('request-saved')
        print(f"REQUESTED: first OS pid {requested['requestPid']}", flush=True)
        stop()
        launch()
        result = wait_phase('verified')
        if result['requestPid'] == result['restartPid']:
            raise RuntimeError('No process transition verified')
        result['hostStopMethod'] = ('adb am force-stop' if args.platform == 'android'
                                    else 'simctl terminate')
        result['platform'] = args.platform
        (args.output / 'verified.json').write_text(json.dumps(result, indent=2))
        capture('fresh-onboarding')
        print(f"VERIFIED: restarted OS pid {result['restartPid']}; v2 restored", flush=True)
    finally:
        # Leave synthetic data/evidence intact, but stop any running QA timer.
        try:
            stop()
        except (subprocess.CalledProcessError, RuntimeError):
            pass


if __name__ == '__main__':
    main()
