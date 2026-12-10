from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
for platform in ('windows', 'linux'):
    folder = ROOT / platform
    if not folder.exists():
        continue
    for path in folder.rglob('CMakeLists.txt'):
        text = path.read_text(encoding='utf-8')
        if 'CMAKE_CXX_STANDARD' in text:
            text = re.sub(r'set\(CMAKE_CXX_STANDARD\s+\d+\)', 'set(CMAKE_CXX_STANDARD 20)', text)
        else:
            text = 'set(CMAKE_CXX_STANDARD 20)\n' + text
        path.write_text(text, encoding='utf-8')
