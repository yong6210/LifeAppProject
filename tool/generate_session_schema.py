#!/usr/bin/env python3
"""Generate Session's Isar adapter without changing the Flutter app's lockfile.

The vendored generator needs analyzer 8; Flutter 3.35's test dependencies need
analyzer <8. Run code generation in a temporary pure-Dart package instead.
Requires LIFEAPP_FLUTTER_ROOT pointing to the SDK in .flutter-version.
"""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
sdk = os.environ.get('LIFEAPP_FLUTTER_ROOT')
if not sdk:
    raise SystemExit('Set LIFEAPP_FLUTTER_ROOT to the pinned Flutter SDK.')
subprocess.run([str(root / 'tool/flutterw'), '--version'], check=True)
dart = str(Path(sdk) / 'bin/dart')
with tempfile.TemporaryDirectory(prefix='life-session-codegen-') as directory:
    work = Path(directory)
    (work / 'lib').mkdir()
    shutil.copy2(root / 'lib/models/session.dart', work / 'lib/session.dart')
    manifest = {
        'name': 'life_session_codegen',
        'environment': {'sdk': '>=3.9.0 <4.0.0'},
        'dependencies': {'isar': '3.1.0+1'},
        'dev_dependencies': {
            'build_runner': '2.10.4',
            'analyzer': '8.4.1',
            'isar_generator': {'path': str(root / 'packages/isar_generator')},
        },
    }
    # JSON is valid YAML and safely quotes paths containing spaces.
    (work / 'pubspec.yaml').write_text(json.dumps(manifest, indent=2) + '\n')
    subprocess.run([dart, 'pub', 'get'], cwd=work, check=True)
    subprocess.run([dart, 'run', 'build_runner', 'build',
                    '--build-filter=lib/session.g.dart'], cwd=work, check=True)
    shutil.copy2(work / 'lib/session.g.dart', root / 'lib/models/session.g.dart')
