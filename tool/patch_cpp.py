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
    text = main_cpp.read_text(encoding='utf-8')
    include = '#include "app_links/app_links_plugin_c_api.h"'
    if include not in text:
        anchor = '#include "flutter_window.h"'
        if anchor in text:
            text = text.replace(anchor, include + '\\n' + anchor, 1)
        else:
            text = include + '\\n' + text

    if 'SendAppLinkToInstance()' not in text:
        marker = 'int APIENTRY wWinMain'
        start = text.find(marker)
        if start < 0:
            raise SystemExit('Could not find wWinMain in generated Windows runner.')
        brace = text.find('{', start)
        if brace < 0:
            raise SystemExit('Could not find wWinMain function body.')
        text = (
            text[:brace + 1]
            + '\\n  // Forward OAuth deep links to the already-running MR. Note instance.\\n'
            + '  if (SendAppLinkToInstance()) {\\n'
            + '    return 0;\\n'
            + '  }\\n'
            + text[brace + 1:]
        )
    main_cpp.write_text(text, encoding='utf-8')


if (ROOT / 'windows').exists():
    patch_windows_deep_links()
