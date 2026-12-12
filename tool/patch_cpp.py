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
        lines.insert(insert_at, include + '\\n')
        source = ''.join(lines)

    # Give this runner a unique window class so links are never forwarded
    # to a different Flutter desktop application.
    source = source.replace(
        'constexpr const wchar_t kWindowClassName[] = L"FLUTTER_RUNNER_WIN32_WINDOW";',
        'constexpr const wchar_t kWindowClassName[] = L"MR_NOTE_RUNNER_WIN32_WINDOW";',
    )

    # Add the instance-forwarding method to the Win32Window class. Flutter
    # 3.50 uses Create()/Show(); older runners used CreateAndShow().
    if 'SendAppLinkToInstance(const std::wstring& title)' not in header_text:
        class_start = header_text.find('class Win32Window')
        class_end = header_text.rfind('};')
        if class_start < 0 or class_end < class_start:
            raise SystemExit('Could not locate Win32Window class in win32_window.h.')
        header_text = (
            header_text[:class_end]
            + '  bool SendAppLinkToInstance(const std::wstring& title);\\n\\n'
            + header_text[class_end:]
        )

    method = '''bool Win32Window::SendAppLinkToInstance(const std::wstring& title) {
  (void)title;
  // Find the existing MR. Note window and deliver the OAuth callback to it.
  HWND hwnd = ::FindWindow(kWindowClassName, nullptr);
  if (!hwnd) {
    return false;
  }

  SendAppLink(hwnd);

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
        method_match = re.search(
            r'bool\\s+Win32Window::(?:Create|CreateAndShow)\\s*\\(', source
        )
        if method_match is None:
            raise SystemExit('Could not find Win32Window::Create implementation.')
        source = source[:method_match.start()] + method + source[method_match.start():]

    # The current Flutter template has Create()/Show(); keep backwards
    # compatibility with older CreateAndShow() templates as well.
    create_match = re.search(
        r'bool\\s+Win32Window::(?:Create|CreateAndShow)\\s*\\(', source
    )
    if create_match is None:
        raise SystemExit('Could not find Win32Window creation method.')
    brace = source.find('{', create_match.start())
    if brace < 0:
        raise SystemExit('Could not find Win32Window creation method body.')
    body_start = brace + 1
    if 'SendAppLinkToInstance(title)' not in source[body_start:body_start + 700]:
        source = (
            source[:body_start]
            + '\\n  if (SendAppLinkToInstance(title)) {\\n'
            + '    return false;\\n'
            + '  }\\n'
            + source[body_start:]
        )

    header.write_text(header_text, encoding='utf-8')
    source_file.write_text(source, encoding='utf-8')


if (ROOT / 'windows').exists():
    patch_windows_deep_links()
