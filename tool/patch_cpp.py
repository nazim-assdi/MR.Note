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


def patch_windows_deep_links() -> None:
    main_cpp = ROOT / 'windows' / 'runner' / 'main.cpp'
    if not main_cpp.exists():
        raise SystemExit('Could not find generated Windows runner main.cpp.')

    source = main_cpp.read_text(encoding='utf-8')
    include = '#include "app_links/app_links_plugin_c_api.h"'

    if include not in source:
        lines = source.splitlines(keepends=True)
        include_positions = [
            index for index, line in enumerate(lines) if line.startswith('#include ')
        ]
        insert_at = include_positions[-1] + 1 if include_positions else 0
        lines.insert(insert_at, include + '\n')
        source = ''.join(lines)

    marker = 'int APIENTRY wWinMain'
    start = source.find(marker)
    if start < 0:
        raise SystemExit('Could not find wWinMain in generated Windows runner.')
    brace = source.find('{', start)
    if brace < 0:
        raise SystemExit('Could not find wWinMain function body.')

    body_start = brace + 1
    if 'SendAppLinkToInstance()' not in source[body_start:body_start + 700]:
        source = (
            source[:body_start]
            + '\n  // Forward an OAuth callback to an already-running MR. Note instance.\n'
            + '  if (SendAppLinkToInstance()) {\n'
            + '    return 0;\n'
            + '  }\n'
            + source[body_start:]
        )

    main_cpp.write_text(source, encoding='utf-8')


if (ROOT / 'windows').exists():
    patch_windows_deep_links()
