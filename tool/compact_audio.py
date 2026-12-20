"""Prepare a disposable Android build checkout. Never commit transcoded files."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse
import json
import subprocess
import tempfile


def compact(file, target):
    header = json.loads(subprocess.check_output([
        'ffprobe', '-v', 'error', '-select_streams', 'a:0',
        '-show_entries', 'stream=bit_rate', '-of', 'json', file,
    ]))['streams'][0]
    if int(header['bit_rate']) <= 64000:
        return
    def decode(path):
        return subprocess.check_output([
            'ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-i', path,
            '-ac', '1', '-ar', '24000', '-f', 's16le', '-',
        ])
    subprocess.run([
        'ffmpeg', '-nostdin', '-v', 'error', '-xerror', '-i', file, '-vn',
        '-map_metadata', '-1', '-ac', '1', '-ar', '24000', '-c:a', 'libmp3lame',
        '-b:a', '64k', target,
    ], check=True)
    original, encoded = decode(file), decode(target)
    if not encoded or abs(len(original) - len(encoded)) > 2400:
        raise ValueError(f'Unexpected playback duration for {file}')
    if target.stat().st_size >= file.stat().st_size:
        target.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true', required=True,
                        help='Replace audio in this disposable checkout')
    parser.parse_args()
    root = Path(__file__).resolve().parents[1] / 'assets'
    files = sorted((root / 'audio/thai').glob('*.mp3'))
    if not files:
        raise ValueError('Missing Thai audio')
    before = sum(f.stat().st_size for f in files)
    with tempfile.TemporaryDirectory(dir=root.parent) as stage:
        targets = [Path(stage) / f.name for f in files]
        with ThreadPoolExecutor(max_workers=4) as pool:
            list(pool.map(compact, files, targets))
        for file, target in zip(files, targets):
            if target.exists():
                target.replace(file)
    after = sum(f.stat().st_size for f in files)
    print(f'{len(files)} audio files: {before} -> {after} bytes, saved {before-after}')


if __name__ == '__main__':
    main()
