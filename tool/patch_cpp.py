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
        anchor = '#include "flutter_window.h"'
        if anchor in source:
            source = source.replace(anchor, include + '\n' + anchor, 1)
        else:
            source = include + '\n' + source

    if 'SendAppLinkToInstance()' not in source:
        marker = 'int APIENTRY wWinMain'
        start = source.find(marker)
        if start < 0:
            raise SystemExit('Could not find wWinMain in generated Windows runner.')
        brace = source.find('{', start)
        if brace < 0:
            raise SystemExit('Could not find wWinMain function body.')
        source = (
            source[:brace + 1]
            + '\n  // Forward OAuth links to the already-running MR. Note instance.\n'
            + '  if (SendAppLinkToInstance()) {\n'
            + '    return 0;\n'
            + '  }\n'
            + source[brace + 1:]
        )
    main_cpp.write_text(source, encoding='utf-8')


if (ROOT / 'windows').exists():
    patch_windows_deep_links()
