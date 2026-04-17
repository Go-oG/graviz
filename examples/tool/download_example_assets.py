#!/usr/bin/env python3
"""根据资源清单下载示例依赖，已有文件通过摘要校验后复用"""

import argparse
from concurrent.futures import ThreadPoolExecutor, as_completed
import gzip
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / 'assets/remote_resources.json'


def download(item):
    destination = ROOT / item['path']
    if item.get('generated'):
        if not destination.is_file():
            raise ValueError(f"请按 assets/OFFLINE_RESOURCES.md 重新生成缩略图: {item['path']}")
        content = destination.read_bytes()
        item['sha256'] = hashlib.sha256(content).hexdigest()
        item['bytes'] = len(content)
        return item
    if destination.is_file():
        cached = destination.read_bytes()
        if not cached.startswith(b'\x1f\x8b') and item.get('sha256') == hashlib.sha256(cached).hexdigest():
            return item
    with tempfile.TemporaryDirectory(prefix='graviz_asset_') as temporary:
        source = Path(temporary) / 'download'
        result = subprocess.run([
            'curl', '--fail', '--location', '--silent', '--show-error', '--compressed',
            '--connect-timeout', '15', '--max-time', '90', '--retry', '2',
            '--output', str(source), item['url'],
        ], capture_output=True, text=True)
        if result.returncode:
            raise RuntimeError(f"{item['url']}: {result.stderr.strip()}")
        content = source.read_bytes()
        if content.startswith(b'\x1f\x8b'):
            content = gzip.decompress(content)
        if not content:
            raise ValueError(f"空资源: {item['url']}")
        if item['kind'] in ('preview', 'image'):
            if content.startswith(b'\x89PNG\r\n\x1a\n'):
                extension = '.png'
            elif content.startswith(b'\xff\xd8\xff'):
                extension = '.jpg'
            elif content.startswith((b'GIF87a', b'GIF89a')):
                extension = '.gif'
            elif content.startswith(b'RIFF') and content[8:12] == b'WEBP':
                extension = '.webp'
            elif content[4:8] == b'ftyp' and b'avif' in content[:32]:
                # AVIF 统一转为 PNG，保持各 Android 版本的图片解码兼容性
                converted = Path(temporary) / 'converted.png'
                subprocess.run(['sips', '-s', 'format', 'png', str(source), '--out', str(converted)], check=True, capture_output=True)
                content = converted.read_bytes()
                extension = '.png'
            else:
                raise ValueError(f"未知图片格式: {item['url']}")
            destination = destination.with_suffix(extension)
            item['path'] = str(destination.relative_to(ROOT))
        elif destination.suffix == '.json':
            json.loads(content)
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(content)
        item['sha256'] = hashlib.sha256(content).hexdigest()
        item['bytes'] = len(content)
    return item


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--workers', type=int, default=12)
    args = parser.parse_args()
    items = json.loads(MANIFEST.read_text())
    errors = []
    with ThreadPoolExecutor(max_workers=args.workers) as executor:
        futures = {executor.submit(download, item): item for item in items}
        for index, future in enumerate(as_completed(futures), 1):
            try:
                item = future.result()
                for alias in item.get('aliases', []):
                    path = ROOT / alias
                    path.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(ROOT / item['path'], path)
            except Exception as error:
                errors.append(str(error))
                print(f'失败: {error}', flush=True)
            if index % 25 == 0 or index == len(items):
                print(f'已处理 {index}/{len(items)}，失败 {len(errors)}', flush=True)
    MANIFEST.write_text(json.dumps(items, ensure_ascii=False, indent=2) + '\n')
    if errors:
        raise SystemExit(1)


if __name__ == '__main__':
    main()
