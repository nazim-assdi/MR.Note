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
    runner = ROOT / 'windows' / 'runner'
    header = runner / 'win32_window.h'
    source_file = runner / 'win32_window.cpp'
    if not header.exists() or not source_file.exists():
        raise SystemExit('Could not find generated Windows runner window files.')

    header_text = header.read_text(encoding='utf-8')
    source = source_file.read_text(encoding='utf-8')

    # Use the Windows implementation supplied by the app_links plugin.
    include = '#include "app_links_windows/app_links_windows_plugin.h"'
    if include not in source:
        lines = source.splitlines(keepends=True)
        insert_at = 0
        for index, line in enumerate(lines):
            if line.startswith('#include '):
                insert_at = index + 1
        lines.insert(insert_at, include + '\n')
        source = ''.join(lines)

    # The method belongs to Win32Window so that links can be forwarded to
    # the existing window when Windows launches the protocol handler again.
    if 'SendAppLinkToInstance(const std::wstring& title)' not in header_text:
        marker = 'bool CreateAndShow('
        start = header_text.find(marker)
        if start < 0:
            raise SystemExit('Could not find Win32Window::CreateAndShow declaration.')
        end = header_text.find(');', start)
        if end < 0:
            raise SystemExit('Could not find end of CreateAndShow declaration.')
        end += 2
        header_text = (
            header_text[:end]
            + '\n  bool SendAppLinkToInstance(const std::wstring& title);'
            + header_text[end:]
        )

    method = '''bool Win32Window::SendAppLinkToInstance(const std::wstring& title) {
  // Find our exact window and dispatch the new OAuth link to it.
  HWND hwnd = ::FindWindow(kWindowClassName, title.c_str());
  if (!hwnd) {
    return false;
  }

  SendAppLink(hwnd);

  // Restore and foreground the existing window after the browser redirect.
  WINDOWPLACEMENT place = { sizeof(WINDOWPLACEMENT) };
  GetWindowPlacement(hwnd, &place);
  switch (place.showCmd) {
    case SW_SHOWMAXIMIZED:
      ShowWindow(hwnd, SW_SHOWMAXIMIZED);
      break;
    case SW_SHOWMINIMIZED:
      ShowWindow(hwnd, SW_RESTORE);
      break;
    default:
      ShowWindow(hwnd, SW_NORMAL);
      break;
  }
  SetWindowPos(0, HWND_TOP, 0, 0, 0, 0,
               SWP_SHOWWINDOW | SWP_NOSIZE | SWP_NOMOVE);
  SetForegroundWindow(hwnd);
  return true;
}

'''
    if 'bool Win32Window::SendAppLinkToInstance(' not in source:
        marker = 'bool Win32Window::CreateAndShow('
        start = source.find(marker)
        if start < 0:
            raise SystemExit('Could not find Win32Window::CreateAndShow implementation.')
        source = source[:start] + method + source[start:]

    # When Windows invokes mrnote://..., route it into the already-open app
    # before creating a second window.
    marker = 'bool Win32Window::CreateAndShow('
    start = source.find(marker)
    if start < 0:
        raise SystemExit('Could not find Win32Window::CreateAndShow implementation.')
    brace = source.find('{', start)
    if brace < 0:
        raise SystemExit('Could not find CreateAndShow function body.')
    body_start = brace + 1
    if 'SendAppLinkToInstance(title)' not in source[body_start:body_start + 500]:
        source = (
            source[:body_start]
            + '\n  if (SendAppLinkToInstance(title)) {\n'
            + '    return false;\n'
            + '  }\n'
            + source[body_start:]
        )

    header.write_text(header_text, encoding='utf-8')
    source_file.write_text(source, encoding='utf-8')


if (ROOT / 'windows').exists():
    patch_windows_deep_links()
