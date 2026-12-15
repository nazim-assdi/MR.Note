import 'dart:async';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:window_manager/window_manager.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_state.dart';
import 'calculator_engine.dart';
import 'spreadsheet_engine.dart';
import 'models.dart';
import 'notification_service.dart';
import 'reminder_schedule.dart';

class _ThemePalette {
  const _ThemePalette({required this.bg, required this.panel, required this.panel2, required this.line, required this.muted, required this.accent, required this.mint, required this.fg, required this.dark});
  final Color bg, panel, panel2, line, muted, accent, mint, fg;
  final bool dark;
}
const _nightPalette = _ThemePalette(bg: Color(0xFF0C120F), panel: Color(0xFF141E18), panel2: Color(0xFF1B2921), line: Color(0xFF304237), muted: Color(0xFF9BAAA0), accent: Color(0xFFC0D2B5), mint: Color(0xFF91C3A7), fg: Color(0xFFE7EFE9), dark: true);
const _paperPalette = _ThemePalette(bg: Color(0xFFF7F8FB), panel: Color(0xFFFFFFFF), panel2: Color(0xFFF0F2F6), line: Color(0xFFE1E5EC), muted: Color(0xFF697384), accent: Color(0xFF485CB8), mint: Color(0xFF477D9A), fg: Color(0xFF202838), dark: false);
const _eyePalette = _ThemePalette(bg: Color(0xFFF0F3EC), panel: Color(0xFFFAFCF7), panel2: Color(0xFFE8EEE4), line: Color(0xFFD6E0D2), muted: Color(0xFF627064), accent: Color(0xFF52775B), mint: Color(0xFF648A6C), fg: Color(0xFF243328), dark: false);
_ThemePalette _activePalette = _eyePalette;
Color get bg => _activePalette.bg;
Color get panel => _activePalette.panel;
Color get panel2 => _activePalette.panel2;
Color get line => _activePalette.line;
Color get muted => _activePalette.muted;
Color _designAccent = const Color(0xFF2876E8);
Color _designMint = const Color(0xFF3AA7A0);
double _designRadius = 16;
double _designFontScale = 1;
bool _designCompact = false;
Color get accent => _designAccent;
Color get mint => _designMint;
Color get fg => _activePalette.fg;
double get uiRadius => _designRadius;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'https://rmgzkztemzxrmzgiswqz.supabase.co',
    publishableKey: 'sb_publishable_Ek9ZZV7VdAfOtSciZnwcnA_nL1zK6DK',
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      detectSessionInUriPredicate: (uri) =>
          uri.scheme == 'mrnote' && uri.host == 'login-callback',
    ),
  );
  await NotificationService.instance.initialize();
  if (Platform.isWindows || Platform.isLinux) {
    final window = WindowManager.instance.getCurrent();
    if (window != null) {
      window.title = 'MR. Note — Your private workspace';
      window.minimumSize = const Size(860, 580).toNative();
      // Start in a comfortable windowed size instead of covering smaller displays.
      window.setSize(const Size(1100, 700).toNative(), false);
      window.center();
      window.show();
    }
  }
  runApp(const MrNoteApp());
}

class MrNoteApp extends StatefulWidget {
  const MrNoteApp({super.key});
  @override
  State<MrNoteApp> createState() => _MrNoteAppState();
}

class _MrNoteAppState extends State<MrNoteApp> with WidgetsBindingObserver {
  final controller = AppController();
  bool ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    controller.initialize().then((_) {
      if (mounted) {
        setState(() => ready = true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      unawaited(controller.flushLocalSave().catchError((_) {}));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.dispose();
    NotificationService.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        _activePalette = switch (controller.themePreset) {
          'paper' => _paperPalette,
          'midnight' => _nightPalette,
          _ => _eyePalette,
        };
        final brightness = _activePalette.dark ? Brightness.dark : Brightness.light;
        final accentPair = switch (controller.accentPreset) {
          'teal' => (Color(0xFF087F8C), Color(0xFF32A89B)),
          'violet' => (Color(0xFF7754C8), Color(0xFF9A7BE8)),
          'amber' => (Color(0xFFB97816), Color(0xFFE0A43B)),
          'rose' => (Color(0xFFC04471), Color(0xFFE07998)),
          'sage' => (Color(0xFF52775B), Color(0xFF648A6C)),
          _ => (Color(0xFF2876E8), Color(0xFF3AA7A0)),
        };
        _designAccent = accentPair.$1;
        _designMint = accentPair.$2;
        _designRadius = controller.cornerRadius;
        _designFontScale = controller.fontScale;
        _designCompact = controller.compactLayout;
        final scheme = ColorScheme.fromSeed(seedColor: accent, brightness: brightness)
            .copyWith(primary: accent, secondary: mint, surface: panel, onSurface: fg);
        final theme = ThemeData(
          useMaterial3: true,
          brightness: brightness,
          colorScheme: scheme,
          scaffoldBackgroundColor: bg,
          visualDensity: _designCompact ? VisualDensity.compact : VisualDensity.standard,
          materialTapTargetSize: _designCompact ? MaterialTapTargetSize.shrinkWrap : MaterialTapTargetSize.padded,
          fontFamily: 'Segoe UI',
          textTheme: ThemeData(brightness: brightness).textTheme.apply(bodyColor: fg, displayColor: fg),
          iconTheme: IconThemeData(color: muted, size: 20),
          appBarTheme: AppBarTheme(backgroundColor: panel, foregroundColor: fg, elevation: 0, centerTitle: false),
          cardTheme: CardThemeData(color: panel, elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(uiRadius)), side: BorderSide(color: line))),
          inputDecorationTheme: InputDecorationTheme(
            filled: true, fillColor: panel2, hintStyle: TextStyle(color: muted),
            contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(uiRadius * .78), borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(uiRadius * .78), borderSide: BorderSide(color: line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(uiRadius * .78), borderSide: BorderSide(color: accent, width: 1.25)),
          ),
          snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: _activePalette.dark ? Color(0xFF26334A) : Color(0xFF344253), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          dialogTheme: DialogThemeData(backgroundColor: panel, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(uiRadius + 3))),
        );
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'MR. Note',
          theme: theme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(_designFontScale)),
            child: child ?? SizedBox.shrink(),
          ),
          home: ready ? AppShell(controller: controller) : _Splash(),
        );
      },
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      _Mark(size: 72), SizedBox(height: 18),
      Text('MR. Note', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
      SizedBox(height: 7),
      Text('Your ideas, beautifully organized', style: TextStyle(color: muted)),
      SizedBox(height: 25), SizedBox(width: 90, child: LinearProgressIndicator(minHeight: 3)),
    ])),
  );
}

class _Mark extends StatelessWidget {
  const _Mark({this.size = 38});
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * .30),
    child: Image.asset(
      'assets/mr_note.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stack) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(size * .30),
        ),
        child: Icon(Icons.edit_note_rounded, color: accent, size: size * .58),
      ),
    ),
  );
}

enum _Page { notes, favorites, reminders, calculator, spreadsheet, settings, trash }

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});
  final AppController controller;
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  _Page page = _Page.notes;
  String search = '';
  DateTime now = DateTime.now();
  Timer? clock;

  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() => now = DateTime.now());
      }
    });
  }

  @override
  void dispose() {
    clock?.cancel();
    super.dispose();
  }

  void _go(_Page p) {
    setState(() {
      page = p;
      search = '';
      if (p == _Page.notes) {
        widget.controller.setFolder('All notes');
      }
      if (p == _Page.favorites) {
        widget.controller.setFolder('Favorites');
      }
      if (p == _Page.trash) {
        widget.controller.setFolder('Trash');
      }
    });
  }

  void _folder(String value) {
    setState(() {
      page = _Page.notes;
      search = '';
      widget.controller.setFolder(value);
    });
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _showAccountDialog() async {
    var busy = false;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) {
          final email = widget.controller.supabaseEmail;
          return AlertDialog(
            title: Row(children: [
              Icon(Icons.account_circle_rounded, color: accent),
              SizedBox(width: 10),
              Text('Your account'),
            ]),
            content: SizedBox(
              width: 390,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    email == null
                        ? 'Connect your Google account to sync notes and spreadsheets across your devices.'
                        : 'Signed in as',
                    style: TextStyle(color: muted, height: 1.5),
                  ),
                  if (email != null) ...[
                    SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: panel2,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: line),
                      ),
                      child: Row(children: [
                        Icon(Icons.mail_outline_rounded, color: mint),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            email,
                            style: TextStyle(fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ]),
                    ),
                    SizedBox(height: 10),
                    Text(
                      widget.controller.cloudSaveStatus,
                      style: TextStyle(color: mint, fontSize: 12),
                    ),
                    Text(
                      'Changes save on this device first, then sync automatically.',
                      style: TextStyle(color: muted, fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('Close'),
              ),
              if (email == null)
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          refresh(() => busy = true);
                          try {
                            await widget.controller.connectGoogleAccount();
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                            _message('Google account connected. Automatic sync is on.');
                          } catch (error) {
                            _message('Could not connect Google account: $error');
                          } finally {
                            if (dialogContext.mounted) {
                              refresh(() => busy = false);
                            }
                          }
                        },
                  icon: busy
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.login_rounded),
                  label: Text(busy ? 'Waiting for Google…' : 'Continue with Google'),
                )
              else
                OutlinedButton.icon(
                  onPressed: () async {
                    await widget.controller.disconnectSupabase();
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                    _message('Account disconnected. Your local data stays on this device.');
                  },
                  icon: Icon(Icons.logout_rounded),
                  label: Text('Sign out'),
                ),
            ],
          );
        },
      ),
    );
  }
  Future<void> _addReminder(Note? note) async {
    final notes = widget.controller.notes.where((n) => !n.trashed).toList();
    if (notes.isEmpty) {
      _message('Create a note before setting a reminder.');
      return;
    }

    final selected = note ?? widget.controller.selectedNote ?? notes.first;
    final title = TextEditingController(text: selected.title);
    final now = DateTime.now();
    var due = normalizeReminderTime(now.add(const Duration(hours: 1)));
    var repeat = 'Never';
    var validationMessage = '';

    final today = DateTime(now.year, now.month, now.day);
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, refresh) => AlertDialog(
          title: const Text('Create a reminder'),
          content: SizedBox(
            width: 370,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Reminder title'),
                  textCapitalization: TextCapitalization.sentences,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_rounded),
                  title: Text(DateFormat('EEE, d MMM yyyy').format(due)),
                  onTap: () async {
                    final date = await showDatePicker(
                      context: dialogContext,
                      initialDate: due,
                      firstDate: today,
                      lastDate: today.add(const Duration(days: 3650)),
                    );
                    if (date != null) {
                      refresh(() {
                        due = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          due.hour,
                          due.minute,
                        );
                        validationMessage = '';
                      });
                    }
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.alarm_rounded),
                  title: Text(DateFormat('h:mm a').format(due)),
                  onTap: () async {
                    final time = await showTimePicker(
                      context: dialogContext,
                      initialTime: TimeOfDay.fromDateTime(due),
                    );
                    if (time != null) {
                      refresh(() {
                        due = DateTime(
                          due.year,
                          due.month,
                          due.day,
                          time.hour,
                          time.minute,
                        );
                        validationMessage = '';
                      });
                    }
                  },
                ),
                DropdownButtonFormField<String>(
                  initialValue: repeat,
                  decoration: const InputDecoration(labelText: 'Repeat'),
                  items: const ['Never', 'Daily', 'Weekly']
                      .map((value) => DropdownMenuItem(
                            value: value,
                            child: Text(value),
                          ))
                      .toList(),
                  onChanged: (value) => refresh(() {
                    repeat = value ?? 'Never';
                  }),
                ),
                if (validationMessage.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      validationMessage,
                      style: const TextStyle(
                        color: Color(0xFFC65D66),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  'Alarm uses this device’s local time.',
                  style: TextStyle(color: muted, fontSize: 10),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                due = normalizeReminderTime(due);
                if (!due.isAfter(DateTime.now())) {
                  refresh(() {
                    validationMessage =
                        'Choose a future time. This time has already passed.';
                  });
                  return;
                }
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Save reminder'),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      final result = await widget.controller.addReminder(
        title: title.text.trim().isEmpty ? selected.title : title.text.trim(),
        noteId: selected.id,
        dueAt: normalizeReminderTime(due),
        repeat: repeat,
      );
      if (mounted) {
        _message(result.message);
      }
    }
    title.dispose();
  }

  String get _title => switch (page) {
    _Page.notes => widget.controller.activeFolder == 'All notes' ? 'Your workspace' : widget.controller.activeFolder,
    _Page.favorites => 'Favorites',
    _Page.reminders => 'Reminders',
    _Page.calculator => 'Calculator',
    _Page.spreadsheet => 'Spreadsheet',
    _Page.settings => 'Settings',
    _Page.trash => 'Recently deleted',
  };

  Widget _sidebar({required bool compact}) {
    final c = widget.controller;
    return Container(
      width: compact ? 76 : 244,
      decoration: BoxDecoration(color: panel, border: Border(right: BorderSide(color: line))),
      child: Column(children: [
        Padding(
          padding: EdgeInsets.fromLTRB(compact ? 12 : 20, 22, 12, 18),
          child: Row(children: [
            const _Mark(),
            if (!compact) ...[
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('MR. Note', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                Text('PRIVATE WORKSPACE', style: TextStyle(color: muted, fontSize: 8, letterSpacing: 1.2)),
              ])),
            ],
          ]),
        ),
        if (!compact) _Stats(notes: c.activeNoteCount, pins: c.pinnedCount, reminders: c.reminderCount),
        const SizedBox(height: 15),
        _Nav(icon: Icons.notes_rounded, label: 'All notes', active: page == _Page.notes && c.activeFolder == 'All notes', compact: compact, onTap: () => _go(_Page.notes)),
        _Nav(icon: Icons.star_rounded, label: 'Favorites', active: page == _Page.favorites, compact: compact, onTap: () => _go(_Page.favorites)),
        _Nav(icon: Icons.notifications_active_rounded, label: 'Reminders', active: page == _Page.reminders, compact: compact, onTap: () => _go(_Page.reminders)),
        _Nav(icon: Icons.calculate_rounded, label: 'Calculator', active: page == _Page.calculator, compact: compact, onTap: () => _go(_Page.calculator)),
        _Nav(icon: Icons.grid_on_rounded, label: 'Spreadsheet', active: page == _Page.spreadsheet, compact: compact, onTap: () => _go(_Page.spreadsheet)),
        if (!compact) Padding(padding: EdgeInsets.fromLTRB(20, 17, 20, 7), child: Align(alignment: Alignment.centerLeft, child: Text('YOUR FOLDERS', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.2, fontWeight: FontWeight.w800)))),
        Expanded(child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          children: c.folders.map((f) => _Nav(icon: Icons.folder_rounded, label: f, active: page == _Page.notes && c.activeFolder == f, compact: compact, small: true, onTap: () => _folder(f))).toList(),
        )),
        _Nav(icon: Icons.delete_outline_rounded, label: 'Trash', active: page == _Page.trash, compact: compact, onTap: () => _go(_Page.trash)),
        _Nav(icon: Icons.tune_rounded, label: 'Settings', active: page == _Page.settings, compact: compact, onTap: () => _go(_Page.settings)),
        if (!compact) Padding(padding: EdgeInsets.fromLTRB(20, 10, 20, 18), child: Align(alignment: Alignment.centerLeft, child: Text('DEVELOPER: N TECH', style: TextStyle(color: muted, fontSize: 9, letterSpacing: 1.1)))),
      ]),
    );
  }

  Widget _notes({required bool desktop}) {
    final c = widget.controller;
    final list = c.filteredNotes(search);
    return Container(
      width: desktop ? 330 : null,
      decoration: BoxDecoration(color: panel2, border: Border(right: BorderSide(color: line))),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 17, 14, 11),
          child: Row(children: [
            const Expanded(child: Text('Your notes', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
            IconButton.filledTonal(onPressed: () => setState(() => c.createNote(folder: c.folders.contains(c.activeFolder) ? c.activeFolder : 'Personal')), icon: const Icon(Icons.add_rounded), tooltip: 'Create note'),
          ]),
        ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: TextField(onChanged: (v) => setState(() => search = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded, size: 19), hintText: 'Search notes', isDense: true))),
        const SizedBox(height: 12),
        Expanded(child: list.isEmpty
          ? const _Empty(icon: Icons.note_add_outlined, title: 'Nothing here yet', subtitle: 'Create a note or try another search.')
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final note = list[index];
                return _NoteTile(
                  note: note,
                  selected: note.id == c.selectedNoteId,
                  trash: page == _Page.trash,
                  onTap: () {
                    c.selectNote(note.id);
                    if (!desktop) {
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NoteDetailPage(controller: c, note: note, onReminder: () => _addReminder(note))));
                    }
                  },
                  onRestore: () => c.restoreNote(note.id),
                  onDelete: () => c.deleteForever(note.id),
                );
              },
            ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(15, 6, 15, 14), child: Row(children: [
          Icon(Icons.cloud_done_outlined, color: mint, size: 14),
          const SizedBox(width: 7),
          Expanded(child: Text(c.supabaseEmail != null ? c.cloudSaveStatus : c.saveStatus, style: TextStyle(color: muted, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ])),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final desktop = width >= 1040;
    final c = widget.controller;
    final content = switch (page) {
      _Page.notes || _Page.favorites || _Page.trash => Row(children: [
        Expanded(child: _notes(desktop: desktop)),
        if (desktop) Expanded(child: c.selectedNote == null ? const _Empty(icon: Icons.edit_note_rounded, title: 'Choose a note', subtitle: 'Select a note to start writing.') : NoteEditor(controller: c, note: c.selectedNote!, onReminder: () => _addReminder(c.selectedNote))),
      ]),
      _Page.reminders => ReminderWorkspace(controller: c),
      _Page.calculator => const CalculatorWorkspace(),
      _Page.spreadsheet => SpreadsheetWorkspace(controller: c),
      _Page.settings => SettingsWorkspace(controller: c, onMessage: _message),
    };

    return Scaffold(
      drawer: width < 760 ? Drawer(backgroundColor: panel, child: _sidebar(compact: false)) : null,
      appBar: width < 760 ? AppBar(
        backgroundColor: panel, title: const Text('MR. Note'),
        leading: Builder(builder: (ctx) => IconButton(icon: const Icon(Icons.menu_rounded), onPressed: () => Scaffold.of(ctx).openDrawer())),
        actions: [IconButton(tooltip: c.supabaseEmail == null ? 'Connect account' : c.supabaseEmail!, onPressed: _showAccountDialog, icon: Icon(c.supabaseEmail == null ? Icons.account_circle_outlined : Icons.account_circle_rounded, color: c.supabaseEmail == null ? muted : mint))],
      ) : null,
      body: SafeArea(child: Row(children: [
        if (width >= 760) _sidebar(compact: width < 1040),
        Expanded(child: Column(children: [
          Container(
            height: 76,
            padding: const EdgeInsets.symmetric(horizontal: 25),
            decoration: BoxDecoration(color: bg, border: Border(bottom: BorderSide(color: line))),
            child: Row(children: [
              Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: -.4)),
                Text(DateFormat('EEEE, d MMMM yyyy').format(now), style: TextStyle(color: muted, fontSize: 10)),
              ])),
              Text(DateFormat('hh:mm:ss a').format(now), style: TextStyle(color: accent, fontSize: 13)),
              const SizedBox(width: 12),
              IconButton(tooltip: c.supabaseEmail == null ? 'Connect account' : c.supabaseEmail!, onPressed: _showAccountDialog, icon: Icon(c.supabaseEmail == null ? Icons.account_circle_outlined : Icons.account_circle_rounded, color: c.supabaseEmail == null ? muted : mint)),
              IconButton(tooltip: 'Settings', onPressed: () => _go(_Page.settings), icon: Icon(Icons.settings_outlined, color: muted)),
            ]),
          ),
          Expanded(child: content),
        ])),
      ])),
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.notes, required this.pins, required this.reminders});
  final int notes, pins, reminders;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14),
    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
    decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(uiRadius * .82)),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      _Stat(value: notes, label: 'NOTES'), _Stat(value: pins, label: 'PINNED'), _Stat(value: reminders, label: 'ALERTS'),
    ]),
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final int value;
  final String label;
  @override
  Widget build(BuildContext context) => Column(children: [
    Text('$value', style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 15)),
    Text(label, style: TextStyle(color: muted, fontSize: 8, letterSpacing: .7)),
  ]);
}

class _Nav extends StatelessWidget {
  const _Nav({required this.icon, required this.label, required this.active, required this.compact, required this.onTap, this.small = false});
  final IconData icon;
  final String label;
  final bool active, compact, small;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(8, small ? 1 : 3, 8, small ? 1 : 3),
    child: Tooltip(
      message: compact ? label : '',
      child: Material(
        color: active ? accent.withValues(alpha: .13) : Colors.transparent,
        borderRadius: BorderRadius.circular(uiRadius * .72),
        child: InkWell(
          onTap: onTap, borderRadius: BorderRadius.circular(uiRadius * .72),
          child: SizedBox(height: small ? 39 : 43, child: Row(children: [
            const SizedBox(width: 13),
            Icon(icon, size: 18, color: active ? accent : muted),
            if (!compact) ...[
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: TextStyle(color: active ? fg : muted, fontWeight: active ? FontWeight.w700 : FontWeight.w500, fontSize: 12))),
              if (active) Container(width: 4, height: 20, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 9),
            ],
          ])),
        ),
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = const EdgeInsets.all(18)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(uiRadius), border: Border.all(color: line.withValues(alpha: .8))),
    child: child,
  );
}

class _NoteTile extends StatelessWidget {
  const _NoteTile({required this.note, required this.selected, required this.onTap, this.trash = false, this.onRestore, this.onDelete});
  final Note note;
  final bool selected, trash;
  final VoidCallback onTap;
  final VoidCallback? onRestore, onDelete;
  @override
  Widget build(BuildContext context) {
    final preview = note.body.trim().replaceAll('\n', ' ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(uiRadius * .82),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: .12) : panel2.withValues(alpha: .55),
          borderRadius: BorderRadius.circular(uiRadius * .82),
          border: Border.all(color: selected ? accent.withValues(alpha: .5) : line.withValues(alpha: .55)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(note.title.isEmpty ? 'Untitled note' : note.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800))),
            if (trash) ...[
              IconButton(visualDensity: VisualDensity.compact, tooltip: 'Restore', onPressed: onRestore, icon: Icon(Icons.restore_rounded, size: 15, color: mint)),
              IconButton(visualDensity: VisualDensity.compact, tooltip: 'Delete permanently', onPressed: onDelete, icon: const Icon(Icons.delete_forever_outlined, size: 15, color: Color(0xFFFF8D9C))),
            ] else if (note.pinned) const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF1C879)),
          ]),
          const SizedBox(height: 5),
          Text(preview.isEmpty ? 'No additional text' : preview, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, height: 1.5, color: muted)),
          const SizedBox(height: 9),
          Row(children: [ _Pill(note.folder), const Spacer(), Text(DateFormat('MMM d').format(note.updatedAt), style: TextStyle(fontSize: 9, color: muted)) ]),
        ]),
      ),
    );
  }
}

class NoteEditor extends StatefulWidget {
  const NoteEditor({super.key, required this.controller, required this.note, required this.onReminder});
  final AppController controller;
  final Note note;
  final VoidCallback onReminder;
  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  late final TextEditingController title, body, tags;
  @override
  void initState() {
    super.initState();
    title = TextEditingController(text: widget.note.title);
    body = TextEditingController(text: widget.note.body);
    tags = TextEditingController(text: widget.note.tags.join(', '));
  }

  @override
  void didUpdateWidget(covariant NoteEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.id != widget.note.id) {
      title.text = widget.note.title;
      body.text = widget.note.body;
      tags.text = widget.note.tags.join(', ');
    }
  }

  @override
  void dispose() { title.dispose(); body.dispose(); tags.dispose(); super.dispose(); }

  void _save({String? folder}) {
    widget.controller.updateNote(
      widget.note.id,
      title: title.text,
      body: body.text,
      folder: folder,
      tags: tags.text.split(',').map((v) => v.trim()).where((v) => v.isNotEmpty).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final words = body.text.trim().isEmpty ? 0 : body.text.trim().split(RegExp(r'\s+')).length;
    return Padding(
      padding: const EdgeInsets.all(22),
      child: _Panel(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _Pill(widget.note.folder),
            const SizedBox(width: 8),
            Expanded(child: Text('Edited ${DateFormat('MMM d • h:mm a').format(widget.note.updatedAt)}', style: TextStyle(fontSize: 10, color: muted))),
            IconButton(tooltip: 'Add reminder', onPressed: widget.onReminder, icon: Icon(Icons.alarm_add_rounded, color: mint)),
            IconButton(tooltip: 'Pin note', onPressed: () => widget.controller.togglePin(widget.note.id), icon: Icon(widget.note.pinned ? Icons.star_rounded : Icons.star_border_rounded, color: widget.note.pinned ? const Color(0xFFF1C879) : muted)),
            IconButton(tooltip: 'Move to trash', onPressed: () => widget.controller.trashNote(widget.note.id), icon: Icon(Icons.delete_outline_rounded, color: muted)),
          ]),
          const SizedBox(height: 10),
          TextField(controller: title, onChanged: (_) => _save(), maxLines: 1, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900, letterSpacing: -.7), decoration: const InputDecoration(hintText: 'Note title', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero)),
          Row(children: [
            DropdownButton<String>(
              value: widget.controller.folders.contains(widget.note.folder) ? widget.note.folder : widget.controller.folders.first,
              underline: const SizedBox.shrink(),
              items: widget.controller.folders.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(),
              onChanged: (v) { if (v != null) _save(folder: v); },
            ),
            const SizedBox(width: 12),
            Expanded(child: TextField(controller: tags, onSubmitted: (_) => _save(), onChanged: (_) => _save(), style: const TextStyle(fontSize: 11), decoration: const InputDecoration(hintText: 'Tags, separated by commas', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero))),
          ]),
          Divider(color: line, height: 20),
          Row(children: [
            Text('NOTE CONTENT', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1.1)),
            const Spacer(), Text('$words words  ·  ${body.text.length} characters', style: TextStyle(color: muted, fontSize: 10)),
          ]),
          const SizedBox(height: 8),
          Expanded(child: TextField(
            controller: body,
            onChanged: (_) { setState(() {}); _save(); },
            expands: true, minLines: null, maxLines: null,
            keyboardType: TextInputType.multiline,
            textAlignVertical: TextAlignVertical.top,
            style: TextStyle(fontSize: 14, height: 1.8, color: fg),
            decoration: const InputDecoration(hintText: 'Start writing...\n\nA thought, a plan, a meeting note — keep it here.', filled: false, border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, contentPadding: EdgeInsets.zero),
          )),
          Divider(color: line, height: 17),
          Row(children: [
            Icon(widget.controller.saveStatus.contains('failed') ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded, color: widget.controller.saveStatus.contains('failed') ? const Color(0xFFE0A16D) : mint, size: 15),
            const SizedBox(width: 7),
            Expanded(child: Text(widget.controller.saveStatus, style: TextStyle(color: muted, fontSize: 10), maxLines: 1, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            Text(widget.controller.supabaseEmail == null ? 'Device autosave' : widget.controller.cloudSaveStatus, style: TextStyle(color: muted, fontSize: 9), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ]),
      ),
    );
  }
}

class NoteDetailPage extends StatelessWidget {
  const NoteDetailPage({super.key, required this.controller, required this.note, required this.onReminder});
  final AppController controller;
  final Note note;
  final VoidCallback onReminder;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Edit note'), backgroundColor: panel),
    body: NoteEditor(controller: controller, note: note, onReminder: onReminder),
  );
}

class ReminderWorkspace extends StatelessWidget {
  const ReminderWorkspace({super.key, required this.controller});
  final AppController controller;
  @override
  Widget build(BuildContext context) {
    final reminders = [...controller.reminders]
      ..sort((a, b) => a.dueAt.toLocal().compareTo(b.dueAt.toLocal()));
    final desktopForegroundOnly =
        NotificationService.instance.usesForegroundScheduling;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Intro(
          eyebrow: 'STAY ON TRACK',
          title: 'A little nudge at the right time.',
          subtitle: desktopForegroundOnly
              ? 'Desktop alarms are checked while MR. Note is running. Keep the app open for delivery.'
              : 'Reminders use this device’s local time and stay attached to their notes.',
        ),
        const SizedBox(height: 18),
        Expanded(child: reminders.isEmpty
          ? const _Empty(icon: Icons.notifications_none_rounded, title: 'No reminders yet', subtitle: 'Open a note and tap the alarm icon to add one.')
          : ListView.separated(
              itemCount: reminders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 9),
              itemBuilder: (context, index) {
                final r = reminders[index];
                final found = controller.notes.where((n) => n.id == r.noteId);
                final note = found.isEmpty ? null : found.first;
                return _Panel(child: Row(children: [
                  Container(width: 42, height: 42, decoration: BoxDecoration(color: mint.withValues(alpha: .12), borderRadius: BorderRadius.circular(uiRadius * .72)), child: Icon(Icons.alarm_rounded, color: mint)),
                  const SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    Text(
                      '${DateFormat('EEE, d MMM • h:mm a').format(r.dueAt.toLocal())}  •  ${r.repeat}',
                      style: TextStyle(color: muted, fontSize: 10),
                    ),
                    Text(
                      note?.title ?? 'Note unavailable',
                      style: TextStyle(color: accent, fontSize: 10),
                    ),
                    if (desktopForegroundOnly)
                      const Text(
                        'Keep app open for alarm',
                        style: TextStyle(color: Color(0xFFD19A53), fontSize: 10),
                      ),
                  ])),
                  Switch(
                    value: r.enabled,
                    onChanged: (_) async {
                      final result = await controller.toggleReminder(r);
                      if (!context.mounted) {
                        return;
                      }
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(result.message)),
                      );
                    },
                    activeThumbColor: mint,
                  ),
                  IconButton(
                    tooltip: 'Delete reminder',
                    onPressed: () => controller.deleteReminder(r),
                    icon: Icon(Icons.close_rounded, color: muted, size: 18),
                  ),
                ]));
              },
            )),
      ]),
    );
  }
}

class CalculatorWorkspace extends StatefulWidget {
  const CalculatorWorkspace({super.key});

  @override
  State<CalculatorWorkspace> createState() => _CalculatorWorkspaceState();
}

class _CalculatorWorkspaceState extends State<CalculatorWorkspace> {
  final expression = TextEditingController();
  final history = <String>[];
  String result = '0';
  String? error;
  bool _historyExpanded = false;

  static const _keys = <String>[
    'AC', '⌫', '(', ')',
    '7', '8', '9', '÷',
    '4', '5', '6', '×',
    '1', '2', '3', '−',
    '0', '.', '%', '+',
  ];

  String _format(double value) {
    if (value == 0) {
      return '0';
    }
    final abs = value.abs();
    final raw = abs >= 1e12 || abs < 1e-8
        ? value.toStringAsPrecision(11)
        : value.toStringAsPrecision(12);
    return raw.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  String _errorMessage(Object exception) {
    if (exception is FormatException) {
      return exception.message.toString();
    }
    return 'Check the expression and try again.';
  }

  void _preview(String text) {
    if (text.trim().isEmpty) {
      setState(() {
        result = '0';
        error = null;
      });
      return;
    }
    try {
      final value = CalculatorEngine(text).calculate();
      setState(() {
        result = _format(value);
        error = null;
      });
    } catch (exception) {
      final trimmed = text.trim();
      final incomplete = RegExp(r'[+\-*/÷×^,(]$').hasMatch(trimmed) ||
          trimmed.endsWith('(');
      setState(() {
        result = incomplete ? '…' : '—';
        error = incomplete ? null : _errorMessage(exception);
      });
    }
  }

  void _calculate() {
    if (expression.text.trim().isEmpty) {
      return;
    }
    try {
      final formatted = _format(CalculatorEngine(expression.text).calculate());
      final entry = '${expression.text.trim()} = $formatted';
      setState(() {
        result = formatted;
        error = null;
        if (history.isEmpty || history.first != entry) {
          history.insert(0, entry);
        }
        if (history.length > 20) {
          history.removeLast();
        }
        _historyExpanded = true;
      });
    } catch (exception) {
      setState(() {
        result = '—';
        error = _errorMessage(exception);
      });
    }
  }

  void _insert(String value) {
    final current = expression.text;
    final selection = expression.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, current.length).toInt()
        : current.length;
    final end = selection.isValid
        ? selection.end.clamp(start, current.length).toInt()
        : current.length;
    final next = current.replaceRange(start, end, value);
    expression.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    _preview(next);
  }

  void _backspace() {
    final current = expression.text;
    final selection = expression.selection;
    final end = selection.isValid
        ? selection.end.clamp(0, current.length).toInt()
        : current.length;
    final start = selection.isValid && !selection.isCollapsed
        ? selection.start.clamp(0, end).toInt()
        : (end > 0 ? end - 1 : 0);
    if (start == end) {
      return;
    }
    final next = current.replaceRange(start, end, '');
    expression.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start),
    );
    _preview(next);
  }

  void _clear() {
    expression.clear();
    setState(() {
      result = '0';
      error = null;
    });
  }

  void _press(String key) {
    switch (key) {
      case 'AC':
        _clear();
        return;
      case '⌫':
        _backspace();
        return;
      case '=':
        _calculate();
        return;
      case '√':
        _insert('sqrt(');
        return;
      case 'x²':
        _insert('^2');
        return;
      case 'π':
        _insert('pi');
        return;
      case 'e':
        _insert('e');
        return;
      case '^':
        _insert('^');
        return;
      default:
        _insert(switch (key) {
          '÷' => '/',
          '×' => '*',
          '−' => '-',
          _ => key,
        });
    }
  }

  void _restoreHistory(String entry) {
    final separator = entry.lastIndexOf(' = ');
    final source = separator < 0 ? entry : entry.substring(0, separator);
    expression.value = TextEditingValue(
      text: source,
      selection: TextSelection.collapsed(offset: source.length),
    );
    _preview(source);
  }

  @override
  void dispose() {
    expression.dispose();
    super.dispose();
  }

  Widget _keyButton(String key) {
    final operation = const {'÷', '×', '−', '+'}.contains(key);
    final utility = const {'AC', '⌫', '(', ')'}.contains(key);
    return SizedBox.expand(
      child: FilledButton(
        onPressed: () => _press(key),
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: operation
              ? accent.withValues(alpha: .14)
              : utility
                  ? panel2
                  : panel,
          foregroundColor: operation ? accent : fg,
          side: BorderSide(color: line.withValues(alpha: .8)),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(uiRadius * .62),
          ),
        ),
        child: key == '⌫'
            ? const Icon(Icons.backspace_outlined, size: 17)
            : Text(
                key,
                style: TextStyle(
                  fontSize: key.length > 1 ? 14 : 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: _Panel(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(Icons.calculate_rounded, color: accent, size: 19),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Calculator',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                          ),
                          Text(
                            'Quick · accurate · private',
                            style: TextStyle(fontSize: 10, color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Clear',
                      visualDensity: VisualDensity.compact,
                      onPressed: _clear,
                      icon: Icon(Icons.refresh_rounded, color: muted, size: 19),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    color: panel2,
                    borderRadius: BorderRadius.circular(uiRadius * .72),
                    border: Border.all(color: line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: expression,
                        onChanged: _preview,
                        onSubmitted: (_) => _calculate(),
                        textAlign: TextAlign.right,
                        keyboardType: TextInputType.text,
                        textInputAction: TextInputAction.done,
                        maxLines: 1,
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: fg),
                        decoration: InputDecoration(
                          hintText: 'Enter calculation',
                          hintStyle: TextStyle(color: muted, fontSize: 13),
                          filled: false,
                          isDense: true,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 5),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          result,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 32,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            color: error == null ? accent : muted,
                            letterSpacing: -.8,
                          ),
                        ),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          error!,
                          textAlign: TextAlign.right,
                          style: const TextStyle(color: Color(0xFFC65D66), fontSize: 10),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  alignment: WrapAlignment.start,
                  children: ['√', 'x²', 'π', 'e', '^'].map((key) {
                    return SizedBox(
                      height: 30,
                      child: OutlinedButton(
                        onPressed: () => _press(key),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: mint,
                          side: BorderSide(color: line),
                          padding: const EdgeInsets.symmetric(horizontal: 11),
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(key, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 9),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _keys.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 7,
                    mainAxisSpacing: 7,
                    childAspectRatio: 1.7,
                  ),
                  itemBuilder: (context, index) => _keyButton(_keys[index]),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 44,
                  child: FilledButton(
                    onPressed: _calculate,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: _activePalette.dark ? bg : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(uiRadius * .68),
                      ),
                    ),
                    child: const Text('=', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                  ),
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: history.isEmpty
                      ? null
                      : () => setState(() => _historyExpanded = !_historyExpanded),
                  icon: Icon(
                    _historyExpanded ? Icons.expand_less_rounded : Icons.history_rounded,
                    size: 17,
                  ),
                  label: Text(
                    history.isEmpty
                        ? 'History appears here'
                        : 'History · ${history.length}',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: muted,
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    minimumSize: const Size(0, 30),
                  ),
                ),
                if (_historyExpanded && history.isNotEmpty) ...[
                  Divider(height: 1, color: line),
                  const SizedBox(height: 4),
                  ...history.take(6).map((entry) {
                    final separator = entry.lastIndexOf(' = ');
                    final source = separator < 0 ? entry : entry.substring(0, separator);
                    final answer = separator < 0 ? '' : entry.substring(separator + 3);
                    return InkWell(
                      onTap: () => _restoreHistory(entry),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                source,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: muted, fontSize: 11),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              answer,
                              style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(width: 4),
                            Icon(Icons.north_west_rounded, color: muted, size: 13),
                          ],
                        ),
                      ),
                    );
                  }),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() {
                        history.clear();
                        _historyExpanded = false;
                      }),
                      child: const Text('Clear history', style: TextStyle(fontSize: 10)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetSnapshot {
  _SheetSnapshot({
    required Map<String, String> cells,
    required Map<String, Map<String, dynamic>> styles,
  })  : cells = Map<String, String>.from(cells),
        styles = {
          for (final entry in styles.entries)
            entry.key: Map<String, dynamic>.from(entry.value),
        };

  factory _SheetSnapshot.fromBook(SpreadsheetBook book) =>
      _SheetSnapshot(cells: book.cells, styles: book.cellStyles);

  final Map<String, String> cells;
  final Map<String, Map<String, dynamic>> styles;

  bool sameAs(_SheetSnapshot other) {
    if (cells.length != other.cells.length ||
        styles.length != other.styles.length) {
      return false;
    }
    for (final entry in cells.entries) {
      if (other.cells[entry.key] != entry.value) return false;
    }
    for (final entry in styles.entries) {
      final otherStyle = other.styles[entry.key];
      if (otherStyle == null || otherStyle.length != entry.value.length) {
        return false;
      }
      for (final item in entry.value.entries) {
        if (otherStyle[item.key] != item.value) return false;
      }
    }
    return true;
  }
}

class SpreadsheetWorkspace extends StatefulWidget {
  const SpreadsheetWorkspace({super.key, required this.controller});
  final AppController controller;

  @override
  State<SpreadsheetWorkspace> createState() => _SpreadsheetWorkspaceState();
}

class _SpreadsheetWorkspaceState extends State<SpreadsheetWorkspace> {
  int _columnCount = 26;
  int _rowCount = 100;
  String? _bookId;
  String _selectedCell = 'A1';
  String _selectionAnchor = 'A1';
  String _selectionExtent = 'A1';
  bool _dragSelecting = false;
  final GlobalKey _gridKey = GlobalKey();
  String? _editingCell;
  late final TextEditingController _formula;
  late final TextEditingController _cellEditor;
  late final TextEditingController _nameBox;
  late final FocusNode _gridFocus;
  late final FocusNode _cellFocus;
  final ScrollController _horizontal = ScrollController();
  final ScrollController _vertical = ScrollController();
  final List<_SheetSnapshot> _undoStack = [];
  final List<_SheetSnapshot> _redoStack = [];
  _SheetSnapshot? _editBefore;
  _SheetSnapshot? _formulaBefore;

  @override
  void initState() {
    super.initState();
    _bookId = widget.controller.spreadsheets.isEmpty
        ? null
        : widget.controller.spreadsheets.first.id;
    _formula = TextEditingController();
    _cellEditor = TextEditingController();
    _nameBox = TextEditingController(text: _selectedCell);
    _gridFocus = FocusNode(debugLabel: 'Spreadsheet grid');
    _cellFocus = FocusNode(debugLabel: 'Spreadsheet cell editor');
    _syncFormula();
    _ensureGridSize();
  }

  @override
  void dispose() {
    unawaited(widget.controller.flushLocalSave().catchError((_) {}));
    _formula.dispose();
    _cellEditor.dispose();
    _nameBox.dispose();
    _gridFocus.dispose();
    _cellFocus.dispose();
    _horizontal.dispose();
    _vertical.dispose();
    super.dispose();
  }

  SpreadsheetBook? get _book {
    for (final item in widget.controller.spreadsheets) {
      if (item.id == _bookId) return item;
    }
    return widget.controller.spreadsheets.isEmpty
        ? null
        : widget.controller.spreadsheets.first;
  }

  String _columnName(int index) {
    var value = index;
    var result = '';
    while (value > 0) {
      value--;
      result = String.fromCharCode(65 + value % 26) + result;
      value ~/= 26;
    }
    return result;
  }

  int _columnNumber(String name) {
    var result = 0;
    for (final code in name.toUpperCase().codeUnits) {
      result = result * 26 + code - 64;
    }
    return result;
  }

  String _address(int column, int row) => '${_columnName(column)}$row';

  (int, int) _coordinates(String address) {
    final match = RegExp(r'^([A-Z]+)([1-9][0-9]*)
    final book = _book;
    if (book == null) return;
    for (final address in book.cells.keys) {
      final position = _coordinates(address);
      if (position.$1 > _columnCount) _columnCount = position.$1 + 5;
      if (position.$2 > _rowCount) _rowCount = position.$2 + 20;
    }
  }

  _SheetSnapshot? _snapshot() {
    final book = _book;
    return book == null ? null : _SheetSnapshot.fromBook(book);
  }

  void _pushHistory(List<_SheetSnapshot> stack, _SheetSnapshot snapshot) {
    stack.add(snapshot);
    if (stack.length > 100) stack.removeAt(0);
  }

  void _commitSnapshot(_SheetSnapshot? before) {
    if (before == null) return;
    final after = _snapshot();
    if (after != null && !before.sameAs(after)) {
      _pushHistory(_undoStack, before);
      _redoStack.clear();
    }
  }

  void _commitFormulaEdit() {
    _commitSnapshot(_formulaBefore);
    _formulaBefore = null;
  }

  void _undo() {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    if (_undoStack.isEmpty) return;
    final current = _snapshot();
    final previous = _undoStack.removeLast();
    if (current != null) _pushHistory(_redoStack, current);
    widget.controller.restoreSpreadsheetSnapshot(
      book.id,
      previous.cells,
      previous.styles,
    );
    setState(_syncFormula);
  }

  void _redo() {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    if (_redoStack.isEmpty) return;
    final current = _snapshot();
    final next = _redoStack.removeLast();
    if (current != null) _pushHistory(_undoStack, current);
    widget.controller.restoreSpreadsheetSnapshot(
      book.id,
      next.cells,
      next.styles,
    );
    setState(_syncFormula);
  }

  void _applyStyle(String key, dynamic value) {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    final before = _snapshot();
    widget.controller.updateSpreadsheetStyles(
      book.id,
      _selectedAddresses(),
      {key: value},
    );
    if (before != null) {
      _pushHistory(_undoStack, before);
      _redoStack.clear();
    }
  }

  bool _styleEnabled(String key) =>
      _book?.cellStyles[_selectedCell]?[key] == true;

  void _sortRows({required bool descending}) {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    final populated = <int>[];
    var lastRow = 1;
    var lastColumn = 1;
    for (final address in {...book.cells.keys, ...book.cellStyles.keys}) {
      final position = _coordinates(address);
      if (position.$2 > lastRow) lastRow = position.$2;
      if (position.$1 > lastColumn) lastColumn = position.$1;
    }
    if (lastRow < 3) return;
    for (var row = 2; row <= lastRow; row++) {
      populated.add(row);
    }
    final sortColumn = _coordinates(_selectedCell).$1;
    String sortAddress(int row) => _address(sortColumn, row);
    populated.sort((a, b) {
      final av = book.cells[sortAddress(a)] ?? '';
      final bv = book.cells[sortAddress(b)] ?? '';
      final an = double.tryParse(av.replaceAll(',', '').trim());
      final bn = double.tryParse(bv.replaceAll(',', '').trim());
      final comparison = an != null && bn != null
          ? an.compareTo(bn)
          : av.toLowerCase().compareTo(bv.toLowerCase());
      return descending ? -comparison : comparison;
    });

    final before = _snapshot();
    final sortedCells = Map<String, String>.from(book.cells)
      ..removeWhere((address, _) => _coordinates(address).$2 >= 2);
    final sortedStyles = <String, Map<String, dynamic>>{
      for (final entry in book.cellStyles.entries)
        if (_coordinates(entry.key).$2 < 2)
          entry.key: Map<String, dynamic>.from(entry.value),
    };
    for (var index = 0; index < populated.length; index++) {
      final destinationRow = index + 2;
      final sourceRow = populated[index];
      for (var column = 1; column <= lastColumn; column++) {
        final sourceAddress = _address(column, sourceRow);
        final destinationAddress = _address(column, destinationRow);
        final value = book.cells[sourceAddress];
        if (value != null && value.isNotEmpty) {
          sortedCells[destinationAddress] = value;
        }
        final style = book.cellStyles[sourceAddress];
        if (style != null && style.isNotEmpty) {
          sortedStyles[destinationAddress] = Map<String, dynamic>.from(style);
        }
      }
    }
    widget.controller.restoreSpreadsheetSnapshot(
      book.id,
      sortedCells,
      sortedStyles,
    );
    if (before != null) {
      _pushHistory(_undoStack, before);
      _redoStack.clear();
    }
    setState(_syncFormula);
  }

  List<List<String>> _parseDelimited(String raw) {
    final firstLine = raw.split(RegExp(r'[\r\n]')).first;
    final delimiter = firstLine.contains('\t') ? '\t' : ',';
    final rows = <List<String>>[];
    var row = <String>[];
    var value = StringBuffer();
    var quoted = false;
    for (var index = 0; index < raw.length; index++) {
      final character = raw[index];
      if (character == '"') {
        if (quoted && index + 1 < raw.length && raw[index + 1] == '"') {
          value.write('"');
          index++;
        } else {
          quoted = !quoted;
        }
      } else if (!quoted && character == delimiter) {
        row.add(value.toString());
        value = StringBuffer();
      } else if (!quoted && (character == '\n' || character == '\r')) {
        if (character == '\r' &&
            index + 1 < raw.length &&
            raw[index + 1] == '\n') {
          index++;
        }
        row.add(value.toString());
        value = StringBuffer();
        rows.add(row);
        row = <String>[];
      } else {
        value.write(character);
      }
    }
    row.add(value.toString());
    if (row.length > 1 || row.first.isNotEmpty || rows.isEmpty) {
      rows.add(row);
    }
    while (rows.length > 1 && rows.last.every((cell) => cell.isEmpty)) {
      rows.removeLast();
    }
    return rows;
  }

  Future<void> _exportCsv() async {
    final book = _book;
    if (book == null) return;
    var lastRow = 1;
    var lastColumn = 1;
    for (final address in book.cells.keys) {
      final position = _coordinates(address);
      if (position.$2 > lastRow) lastRow = position.$2;
      if (position.$1 > lastColumn) lastColumn = position.$1;
    }
    final output = StringBuffer();
    for (var row = 1; row <= lastRow; row++) {
      final values = <String>[];
      for (var column = 1; column <= lastColumn; column++) {
        final raw = book.cells[_address(column, row)] ?? '';
        values.add('"${raw.replaceAll('"', '""')}"');
      }
      output.writeln(values.join(','));
    }
    await Clipboard.setData(ClipboardData(text: output.toString()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV copied. Paste it into Excel or Google Sheets.')),
      );
    }
  }

  void _syncFormula() {
    final book = _book;
    if (book == null) {
      _formula.clear();
      return;
    }
    final value = book.cells[_selectedCell] ?? '';
    _formula.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _selectCell(
    String address,
    SpreadsheetBook book, {
    bool extend = false,
  }) {
    _commitFormulaEdit();
    if (_editingCell != null) _finishEditing();
    setState(() {
      if (!extend) _selectionAnchor = address;
      _selectionExtent = address;
      _selectedCell = address;
      _nameBox.text = address;
      final value = book.cells[address] ?? '';
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
    _gridFocus.requestFocus();
  }

  void _startEditing({String? initialValue}) {
    final book = _book;
    if (book == null) return;
    _editBefore ??= _snapshot();
    final address = _selectedCell;
    final value = initialValue ?? book.cells[address] ?? '';
    setState(() {
      _editingCell = address;
      _cellEditor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
    if (initialValue != null) _applyFormula(initialValue);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editingCell != address) return;
      _cellFocus.requestFocus();
      _cellEditor.selection = TextSelection.collapsed(
        offset: _cellEditor.text.length,
      );
    });
  }

  void _finishEditing({bool moveDown = false}) {
    if (_editingCell == null) return;
    final before = _editBefore;
    _editBefore = null;
    setState(() => _editingCell = null);
    _commitSnapshot(before);
    if (moveDown) {
      _moveSelection(0, 1);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _gridFocus.requestFocus();
    });
  }

  void _applyFormula(String value) {
    final book = _book;
    if (book == null) return;
    if (_editingCell == _selectedCell && _cellEditor.text != value) {
      _cellEditor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    widget.controller.updateSpreadsheetCell(book.id, _selectedCell, value, notify: false);
  }

  void _onCellChanged(String value) {
    if (_formula.text != value) {
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    _applyFormula(value);
  }

  void _setSelectedValue(String value) {
    final before = _snapshot();
    _formula.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _applyFormula(value);
    if (_editingCell == _selectedCell) {
      _cellEditor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    _commitSnapshot(before);
  }

  void _moveSelection(
    int columnDelta,
    int rowDelta, {
    bool extend = false,
  }) {
    final position = _coordinates(_selectedCell);
    var column = position.$1 + columnDelta;
    var row = position.$2 + rowDelta;
    if (column < 1) column = 1;
    if (row < 1) row = 1;
    if (column > _columnCount || row > _rowCount) {
      setState(() {
        if (column > _columnCount) _columnCount = column + 5;
        if (row > _rowCount) _rowCount = row + 20;
      });
    }
    final book = _book;
    if (book == null) return;
    _finishEditing();
    _selectCell(_address(column, row), book, extend: extend);
  }

  void _autoSum() {
    final book = _book;
    if (book == null) {
      return;
    }
    final position = _coordinates(_selectedCell);

    bool isNumberOrFormula(String address) {
      final value = (book.cells[address] ?? '').trim();
      return value.startsWith('=') ||
          double.tryParse(value.replaceAll(',', '')) != null;
    }

    String? rangeFormula(int column, int row, {required bool vertical}) {
      final current = vertical ? row - 1 : column - 1;
      if (current < 1) {
        return null;
      }
      var start = current;
      bool occupied(int index) => isNumberOrFormula(
            vertical ? _address(column, index) : _address(index, row),
          );
      if (!occupied(current)) {
        return null;
      }
      while (start > 1 && occupied(start - 1)) {
        start--;
      }
      final first = vertical ? _address(column, start) : _address(start, row);
      final last = vertical ? _address(column, current) : _address(current, row);
      return '=SUM($first:$last)';
    }

    final formula = rangeFormula(position.$1, position.$2, vertical: true) ??
        rangeFormula(position.$1, position.$2, vertical: false);
    if (formula == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a blank cell directly below or beside numbers to use AutoSum.'),
        ),
      );
      return;
    }
    _setSelectedValue(formula);
    _gridFocus.requestFocus();
  }

  Future<void> _cutSelectedCell() async {
    final book = _book;
    if (book == null) return;
    await _copySelectedCell();
    final before = _snapshot();
    widget.controller.updateSpreadsheetCells(
      book.id,
      {for (final address in _selectedAddresses()) address: ''},
    );
    _commitSnapshot(before);
    _syncFormula();
  }

  Future<void> _copySelectedCell() async {
    final book = _book;
    if (book == null) return;
    final bounds = _selectionBounds();
    final rows = <String>[];
    for (var row = bounds.$2; row <= bounds.$4; row++) {
      final values = <String>[];
      for (var column = bounds.$1; column <= bounds.$3; column++) {
        final value = book.cells[_address(column, row)] ?? '';
        values.add(value.replaceAll('\t', ' ').replaceAll('\r', ' ').replaceAll('\n', ' '));
      }
      rows.add(values.join('\t'));
    }
    await Clipboard.setData(ClipboardData(text: rows.join('\n')));
  }

  Future<void> _pasteCells() async {
    final book = _book;
    if (book == null) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text;
    if (raw == null || raw.isEmpty) return;
    final rows = _parseDelimited(raw);
    if (rows.isEmpty) return;
    final origin = _coordinates(_selectedCell);
    final changes = <String, String>{};
    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        changes[_address(origin.$1 + column, origin.$2 + row)] =
            rows[row][column];
      }
    }
    if (changes.isEmpty) return;
    final before = _snapshot();
    widget.controller.updateSpreadsheetCells(book.id, changes);
    setState(() {
      final lastColumn = origin.$1 +
          rows.fold<int>(
            0,
            (maximum, row) =>
                row.length > maximum ? row.length : maximum,
          ) -
          1;
      final lastRow = origin.$2 + rows.length - 1;
      if (lastColumn > _columnCount) _columnCount = lastColumn + 5;
      if (lastRow > _rowCount) _rowCount = lastRow + 20;
      _selectionAnchor = _selectedCell;
      _selectionExtent = _address(lastColumn, lastRow);
      _formula.text = changes[_selectedCell] ?? '';
    });
    _commitSnapshot(before);
  }

  KeyEventResult _handleGridKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _editingCell != null) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final control = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;

    if (control && key == LogicalKeyboardKey.keyC) {
      unawaited(_copySelectedCell());
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyX) {
      unawaited(_cutSelectedCell());
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyV) {
      unawaited(_pasteCells());
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyZ) {
      _undo();
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyY) {
      _redo();
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyB) {
      _applyStyle('bold', !_styleEnabled('bold'));
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyI) {
      _applyStyle('italic', !_styleEnabled('italic'));
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyS) {
      unawaited(widget.controller.flushLocalSave().catchError((_) {}));
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.space) {
      _selectWholeColumn(_coordinates(_selectedCell).$1);
      return KeyEventResult.handled;
    }
    if (shift && key == LogicalKeyboardKey.space) {
      _selectWholeRow(_coordinates(_selectedCell).$2);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _moveSelection(0, shift ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab) {
      _moveSelection(shift ? -1 : 1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveSelection(0, -1, extend: shift);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveSelection(0, 1, extend: shift);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _moveSelection(-1, 0, extend: shift);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _moveSelection(1, 0, extend: shift);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f2) {
      _startEditing();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      _setSelectedValue('');
      return KeyEventResult.handled;
    }

    final character = event.character;
    if (!control &&
        !HardwareKeyboard.instance.isAltPressed &&
        character != null &&
        character.isNotEmpty &&
        character.runes.every((rune) => rune >= 32)) {
      _startEditing(initialValue: character);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _newBook() async {
    final name = TextEditingController(text: 'New spreadsheet');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create spreadsheet'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Spreadsheet name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final book = widget.controller.createSpreadsheet(
        title: name.text.trim(),
      );
      _undoStack.clear();
      _redoStack.clear();
      _editBefore = null;
      _formulaBefore = null;
      setState(() {
        _bookId = book.id;
        _selectedCell = 'A1';
        _selectionAnchor = 'A1';
        _selectionExtent = 'A1';
        _nameBox.text = 'A1';
        _editingCell = null;
        _rowCount = 100;
        _columnCount = 26;
        _formula.clear();
      });
    }
    name.dispose();
  }

  Future<void> _renameBook(SpreadsheetBook book) async {
    final name = TextEditingController(text: book.parentTitle);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename spreadsheet'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      widget.controller.renameSpreadsheet(book.id, name.text);
    }
    name.dispose();
  }

  Future<void> _addSheet(SpreadsheetBook book) async {
    _commitFormulaEdit();
    _finishEditing();
    final sheet = widget.controller.createSpreadsheetSheet(book.parentId);
    _undoStack.clear();
    _redoStack.clear();
    _editBefore = null;
    _formulaBefore = null;
    setState(() {
      _bookId = sheet.id;
      _selectedCell = 'A1';
      _selectionAnchor = 'A1';
      _selectionExtent = 'A1';
      _nameBox.text = 'A1';
      _editingCell = null;
      _rowCount = 100;
      _columnCount = 26;
      _formula.clear();
    });
  }

  void _switchSheet(SpreadsheetBook sheet) {
    if (sheet.id == _bookId) return;
    _commitFormulaEdit();
    _finishEditing();
    _undoStack.clear();
    _redoStack.clear();
    _editBefore = null;
    _formulaBefore = null;
    setState(() {
      _bookId = sheet.id;
      _selectedCell = 'A1';
      _selectionAnchor = 'A1';
      _selectionExtent = 'A1';
      _nameBox.text = 'A1';
      _editingCell = null;
      _rowCount = 100;
      _columnCount = 26;
      _syncFormula();
      _ensureGridSize();
    });
  }

  Future<void> _renameSheet(SpreadsheetBook sheet) async {
    final name = TextEditingController(text: sheet.title);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename sheet'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Sheet name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Rename'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      widget.controller.renameSpreadsheetSheet(sheet.id, name.text);
    }
    name.dispose();
  }

  void _deleteSheet(SpreadsheetBook sheet, List<SpreadsheetBook> workbookSheets) {
    if (workbookSheets.length <= 1) return;
    final wasCurrent = _bookId == sheet.id;
    if (wasCurrent) {
      _commitFormulaEdit();
      _finishEditing();
    }
    widget.controller.deleteSpreadsheetSheet(sheet.id);
    if (wasCurrent) {
      final next = widget.controller.spreadsheets
          .where((item) => item.parentId == sheet.parentId)
          .first;
      _undoStack.clear();
      _redoStack.clear();
      _editBefore = null;
      _formulaBefore = null;
      setState(() {
        _bookId = next.id;
        _selectedCell = 'A1';
        _selectionAnchor = 'A1';
        _selectionExtent = 'A1';
        _nameBox.text = 'A1';
        _editingCell = null;
        _rowCount = 100;
        _columnCount = 26;
        _syncFormula();
        _ensureGridSize();
      });
    } else {
      setState(() {});
    }
  }

  String _formattedCell(
    SpreadsheetBook book,
    SpreadsheetEngine engine,
    String address,
  ) {
    final style = book.cellStyles[address];
    final format = style?['format']?.toString() ?? 'general';
    final raw = engine.display(address);
    if (format == 'general' || raw.isEmpty || raw == '#ERROR') return raw;
    try {
      final number = engine.evaluate(address);
      return switch (format) {
        'number' => NumberFormat('#,##0.00').format(number),
        'currency' => NumberFormat.currency(
            locale: 'en_US',
            symbol: '৳',
            decimalDigits: 2,
          ).format(number),
        'percent' => NumberFormat.percentPattern('en_US').format(number),
        'date' => DateFormat('dd MMM yyyy').format(
            DateTime(1899, 12, 30).add(Duration(days: number.floor())),
          ),
        _ => raw,
      };
    } catch (_) {
      return raw;
    }
  }

  Color _styleColor(dynamic value, Color fallback) {
    if (value is num) return Color(value.toInt());
    return fallback;
  }

  Widget _cell(SpreadsheetBook book, SpreadsheetEngine engine, String address) {
    final selected = address == _selectedCell;
    final inRange = _isAddressSelected(address);
    final editing = _editingCell == address;
    final style = book.cellStyles[address] ?? const <String, dynamic>{};
    final cellFontSize = (style['fontSize'] as num?)?.toDouble() ?? 11;
    final shown = _formattedCell(book, engine, address);
    final background = _styleColor(style['background'], panel);
    final textColor = _styleColor(
      style['foreground'],
      shown == '#ERROR' ? const Color(0xFFC65D66) : fg,
    );
    final alignment = switch (style['align']?.toString()) {
      'center' => Alignment.center,
      'right' => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectCell(address, book),
      onPanStart: (_) => _beginRangeDrag(address, book),
      onPanUpdate: (details) => _updateSelectionFromGlobal(details.globalPosition),
      onPanEnd: (_) => _dragSelecting = false,
      onPanCancel: () => _dragSelecting = false,
      onDoubleTap: () {
        _selectCell(address, book);
        _startEditing();
      },
      child: Container(
        width: 136,
        height: 36,
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(accent.withValues(alpha: .16), background)
              : inRange
                  ? Color.alphaBlend(accent.withValues(alpha: .07), background)
                  : background,
          border: selected
              ? Border.all(color: accent, width: 1.4)
              : inRange
                  ? Border.all(color: accent.withValues(alpha: .22), width: .6)
                  : null,
        ),
        child: editing
            ? TextField(
                key: ValueKey('sheet-cell-$address'),
                controller: _cellEditor,
                focusNode: _cellFocus,
                autofocus: true,
                maxLines: 1,
                onChanged: _onCellChanged,
                onSubmitted: (_) => _finishEditing(moveDown: true),
                textInputAction: TextInputAction.done,
                textAlign: style['align'] == 'center'
                    ? TextAlign.center
                    : style['align'] == 'right'
                        ? TextAlign.right
                        : TextAlign.left,
                style: TextStyle(
                  fontSize: cellFontSize,
                  color: textColor,
                  fontWeight: style['bold'] == true ? FontWeight.w800 : FontWeight.normal,
                  fontStyle: style['italic'] == true ? FontStyle.italic : FontStyle.normal,
                  decoration: style['strike'] == true
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              )
            : Text(
                shown,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: style['align'] == 'center'
                    ? TextAlign.center
                    : style['align'] == 'right'
                        ? TextAlign.right
                        : TextAlign.left,
                style: TextStyle(
                  fontSize: cellFontSize,
                  fontWeight: style['bold'] == true
                      ? FontWeight.w800
                      : selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                  fontStyle: style['italic'] == true
                      ? FontStyle.italic
                      : FontStyle.normal,
                  decoration: style['strike'] == true
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                  color: textColor,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    if (book == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: _newBook,
          icon: const Icon(Icons.add),
          label: const Text('Create spreadsheet'),
        ),
      );
    }
    _ensureGridSize();
    final engine = SpreadsheetEngine(book.cells);
    final controller = widget.controller;
    final cloudConnected = controller.supabaseEmail != null;
    final workbookList = <SpreadsheetBook>[];
    for (final sheet in controller.spreadsheets) {
      if (!workbookList.any((item) => item.parentId == sheet.parentId)) {
        workbookList.add(sheet);
      }
    }
    final workbookSheets = controller.spreadsheets
        .where((sheet) => sheet.parentId == book.parentId)
        .toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: mint.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.grid_on_rounded, color: mint),
              ),
              SizedBox(
                width: 210,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: book.parentId,
                    isExpanded: true,
                    items: workbookList
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.parentId,
                            child: Text(
                              item.parentTitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      final next = controller.spreadsheets
                          .where((item) => item.parentId == value)
                          .first;
                      _switchSheet(next);
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Rename spreadsheet',
                onPressed: () => _renameBook(book),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Add spreadsheet',
                onPressed: _newBook,
                icon: Icon(Icons.add_box_outlined, color: accent),
              ),
              IconButton(
                tooltip: 'Delete spreadsheet',
                onPressed: workbookList.length <= 1
                    ? null
                    : () {
                        controller.deleteSpreadsheet(book.id);
                        _undoStack.clear();
                        _redoStack.clear();
                        _editBefore = null;
                        _formulaBefore = null;
                        setState(() {
                          _bookId = controller.spreadsheets.first.id;
                          _selectedCell = 'A1';
                          _selectionAnchor = 'A1';
                          _selectionExtent = 'A1';
                          _nameBox.text = 'A1';
                          _editingCell = null;
                          _rowCount = 100;
                          _columnCount = 26;
                          _syncFormula();
                          _ensureGridSize();
                        });
                      },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _rowCount += 100),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('100 rows'),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _columnCount += 5),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('5 columns'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'Undo',
                onPressed: _undoStack.isEmpty ? null : _undo,
                icon: const Icon(Icons.undo_rounded, size: 19),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: _redoStack.isEmpty ? null : _redo,
                icon: const Icon(Icons.redo_rounded, size: 19),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Bold',
                onPressed: () => _applyStyle('bold', !_styleEnabled('bold')),
                color: _styleEnabled('bold') ? accent : muted,
                icon: const Icon(Icons.format_bold_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Italic',
                onPressed: () => _applyStyle('italic', !_styleEnabled('italic')),
                color: _styleEnabled('italic') ? accent : muted,
                icon: const Icon(Icons.format_italic_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Strikethrough',
                onPressed: () => _applyStyle('strike', !_styleEnabled('strike')),
                color: _styleEnabled('strike') ? accent : muted,
                icon: const Icon(Icons.strikethrough_s_rounded, size: 20),
              ),
              PopupMenuButton<int>(
                tooltip: 'Font size',
                onSelected: (value) => _applyStyle('fontSize', value),
                itemBuilder: (context) => [
                  for (final size in const [10, 11, 12, 14, 16, 18, 20, 24])
                    PopupMenuItem<int>(
                      value: size,
                      child: Text(
                        '$size',
                        style: TextStyle(fontSize: size.toDouble()),
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Icon(Icons.format_size_rounded, color: muted, size: 19),
                ),
              ),
              PopupMenuButton<int>(
                tooltip: 'Text color',
                onSelected: (value) => _applyStyle(
                  'foreground',
                  value == -1 ? null : value,
                ),
                itemBuilder: (context) => [
                  for (final color in const [
                    0xFF202838,
                    0xFF2876E8,
                    0xFF087F8C,
                    0xFF52775B,
                    0xFFC04471,
                    0xFFB97816,
                    0xFFC65D66,
                    0xFFFFFFFF,
                    -1,
                  ])
                    PopupMenuItem<int>(
                      value: color,
                      child: Row(
                        children: [
                          Container(
                            width: 17,
                            height: 17,
                            decoration: BoxDecoration(
                              color: color == -1 ? Colors.transparent : Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(color: line),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Text(color == -1 ? 'Default text' : 'Text color'),
                        ],
                      ),
                    ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Icon(Icons.format_color_text_rounded, color: muted, size: 19),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Cell alignment',
                onSelected: (value) => _applyStyle('align', value),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'left', child: Text('Align left')),
                  PopupMenuItem(value: 'center', child: Text('Align center')),
                  PopupMenuItem(value: 'right', child: Text('Align right')),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(Icons.format_align_left_rounded, color: muted, size: 19),
                ),
              ),
              PopupMenuButton<int>(
                tooltip: 'Cell background',
                onSelected: (value) => _applyStyle('background', value == -1 ? null : value),
                itemBuilder: (context) => [
                  for (final color in const [
                    0xFFFFFFFF,
                    0xFFE8F5E9,
                    0xFFFFF3CD,
                    0xFFDDEBFF,
                    0xFFFCE4EC,
                    0xFFEDE7F6,
                    0xFF263238,
                  ])
                    PopupMenuItem<int>(
                      value: color,
                      child: Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(color: line),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('Apply fill'),
                        ],
                      ),
                    ),
                  const PopupMenuDivider(),
                  const PopupMenuItem<int>(
                    value: -1,
                    child: Text('Clear fill'),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(Icons.format_color_fill_rounded, color: muted, size: 19),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Number format',
                onSelected: (value) => _applyStyle(
                  'format',
                  value == 'general' ? null : value,
                ),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'general', child: Text('Automatic')),
                  PopupMenuItem(value: 'number', child: Text('Number (1,234.00)')),
                  PopupMenuItem(value: 'currency', child: Text('Currency (৳)')),
                  PopupMenuItem(value: 'percent', child: Text('Percent (25%)')),
                  PopupMenuItem(value: 'date', child: Text('Date')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.numbers_rounded, color: muted, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        'Format',
                        style: TextStyle(fontSize: 11, color: fg),
                      ),
                      Icon(Icons.arrow_drop_down_rounded, color: muted, size: 16),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Sort rows by selected column',
                onSelected: (value) => _sortRows(descending: value == 'desc'),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'asc', child: Text('Sort A → Z / low → high')),
                  PopupMenuItem(value: 'desc', child: Text('Sort Z → A / high → low')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort_rounded, color: muted, size: 18),
                      const SizedBox(width: 4),
                      Text('Sort', style: TextStyle(fontSize: 11, color: fg)),
                    ],
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _autoSum,
                icon: const Icon(Icons.functions_rounded, size: 16),
                label: const Text('AutoSum'),
              ),
              OutlinedButton.icon(
                onPressed: _pasteCells,
                icon: const Icon(Icons.file_download_outlined, size: 16),
                label: const Text('Paste CSV'),
              ),
              OutlinedButton.icon(
                onPressed: _exportCsv,
                icon: const Icon(Icons.file_upload_outlined, size: 16),
                label: const Text('Copy CSV'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Panel(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  child: TextField(
                    controller: _nameBox,
                    textAlign: TextAlign.center,
                    onSubmitted: (value) {
                      final address = value.trim().toUpperCase();
                      if (!RegExp(r'^[A-Z]{1,3}[1-9][0-9]*$')
                          .hasMatch(address)) {
                        return;
                      }
                      final position = _coordinates(address);
                      setState(() {
                        if (position.$1 > _columnCount) {
                          _columnCount = position.$1 + 5;
                        }
                        if (position.$2 > _rowCount) {
                          _rowCount = position.$2 + 20;
                        }
                      });
                      final current = _book;
                      if (current != null) _selectCell(address, current);
                    },
                    decoration: const InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
                Container(width: 1, height: 27, color: line),
                const SizedBox(width: 9),
                Icon(Icons.functions_rounded, color: mint, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _formula,
                    onTap: () => _formulaBefore ??= _snapshot(),
                    onChanged: _applyFormula,
                    onSubmitted: (value) {
                      _applyFormula(value);
                      _commitFormulaEdit();
                      _gridFocus.requestFocus();
                    },
                    onEditingComplete: _commitFormulaEdit,
                    decoration: const InputDecoration(
                      hintText: 'Type a value or formula, e.g. =SUM(B2:B8)',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                    style: TextStyle(fontSize: 12, color: fg),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Expanded(
            child: Focus(
              focusNode: _gridFocus,
              onKeyEvent: _handleGridKey,
              child: _Panel(
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SingleChildScrollView(
                    controller: _vertical,
                    child: SingleChildScrollView(
                      controller: _horizontal,
                      scrollDirection: Axis.horizontal,
                      child: Table(
                        key: _gridKey,
                        defaultColumnWidth: const FixedColumnWidth(136),
                        columnWidths: const {0: FixedColumnWidth(48)},
                        border: TableBorder.all(color: line, width: .65),
                        children: [
                          TableRow(
                            children: [
                              GestureDetector(
                                onTap: _selectAllCells,
                                child: Container(
                                  height: 36,
                                  color: panel2,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.grid_view_rounded,
                                    size: 14,
                                    color: muted,
                                  ),
                                ),
                              ),
                              for (var column = 1;
                                  column <= _columnCount;
                                  column++)
                                GestureDetector(
                                  onTap: () => _selectWholeColumn(column),
                                  child: Container(
                                    height: 36,
                                    color: panel2,
                                    alignment: Alignment.center,
                                    child: Text(
                                      _columnName(column),
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: muted,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          for (var row = 1; row <= _rowCount; row++)
                            TableRow(
                              children: [
                                GestureDetector(
                                  onTap: () => _selectWholeRow(row),
                                  child: Container(
                                    height: 36,
                                    color: panel2,
                                    alignment: Alignment.center,
                                    child: Text(
                                      row.toString(),
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: muted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                for (var column = 1;
                                    column <= _columnCount;
                                    column++)
                                  _cell(book, engine, _address(column, row)),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            height: 40,
            padding: const EdgeInsets.only(left: 5, right: 7),
            decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: line),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Add worksheet',
                  onPressed: () => _addSheet(book),
                  icon: Icon(Icons.add_rounded, color: accent, size: 20),
                  visualDensity: VisualDensity.compact,
                ),
                Container(width: 1, height: 22, color: line),
                const SizedBox(width: 5),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final sheet in workbookSheets)
                          Padding(
                            padding: const EdgeInsets.only(right: 5),
                            child: Container(
                              decoration: BoxDecoration(
                                color: sheet.id == book.id
                                    ? accent.withValues(alpha: .12)
                                    : panel2,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: sheet.id == book.id ? accent : line,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => _switchSheet(sheet),
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        left: 12,
                                        top: 7,
                                        bottom: 7,
                                      ),
                                      child: Text(
                                        sheet.title,
                                        style: TextStyle(
                                          color: sheet.id == book.id ? accent : fg,
                                          fontSize: 11,
                                          fontWeight: sheet.id == book.id
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Sheet options',
                                    onSelected: (value) {
                                      if (value == 'rename') {
                                        _renameSheet(sheet);
                                      } else if (value == 'delete') {
                                        _deleteSheet(sheet, workbookSheets);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'rename',
                                        child: Text('Rename sheet'),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        enabled: workbookSheets.length > 1,
                                        child: const Text('Delete sheet'),
                                      ),
                                    ],
                                    icon: Icon(
                                      Icons.arrow_drop_down_rounded,
                                      size: 17,
                                      color: sheet.id == book.id ? accent : muted,
                                    ),
                                    iconSize: 17,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 28,
                                      minHeight: 28,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                controller.saveStatus == 'Saved on this device'
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_upload_outlined,
                color: controller.saveStatus == 'Saved on this device'
                    ? mint
                    : accent,
                size: 15,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  cloudConnected
                      ? '${controller.saveStatus} · ${controller.cloudSaveStatus}'
                      : '${controller.saveStatus} · Local autosave enabled',
                  style: TextStyle(color: muted, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '$_rowCount rows · $_columnCount columns',
                style: TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Enter: next row  ·  Tab: next column  ·  Ctrl+Z / Ctrl+Y: undo/redo  ·  Ctrl+B / Ctrl+I: style  ·  Ctrl+C / Ctrl+X / Ctrl+V: copy/cut/paste',
            style: TextStyle(color: muted, fontSize: 9),
          ),
          const SizedBox(height: 3),
          Text(
            'Formulas: =SUM(B2:B8) · =AVERAGE(B2:B8) · =MIN(B2:B8) · =MAX(B2:B8) · =COUNT(B2:B8) · =A1*2',
            style: TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class SettingsWorkspace extends StatefulWidget {
  const SettingsWorkspace({super.key, required this.controller, required this.onMessage});
  final AppController controller;
  final ValueChanged<String> onMessage;
  @override
  State<SettingsWorkspace> createState() => _SettingsWorkspaceState();
}

class _SettingsWorkspaceState extends State<SettingsWorkspace> {
  Future<void> _restore() async {
    final input = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Restore backup'),
      content: SizedBox(width: 480, child: TextField(controller: input, minLines: 6, maxLines: 10, decoration: InputDecoration(hintText: 'Paste your MR. Note backup JSON here...'))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Restore'))],
    ));
    if (ok == true) {
      try { await widget.controller.importBackup(input.text); widget.onMessage('Backup restored.'); }
      catch (e) { widget.onMessage('Could not restore backup: $e'); }
    }
    input.dispose();
  }

  Widget _designStudio() {
    const options = <(String, String, Color)>[
      ('blue', 'Ocean', Color(0xFF2876E8)),
      ('teal', 'Teal', Color(0xFF087F8C)),
      ('violet', 'Violet', Color(0xFF7754C8)),
      ('amber', 'Amber', Color(0xFFB97816)),
      ('rose', 'Rose', Color(0xFFC04471)),
      ('sage', 'Sage', Color(0xFF52775B)),
    ];
    final controller = widget.controller;
    return _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(uiRadius * .7)), child: Icon(Icons.tune_rounded, color: accent)),
        SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Design Studio', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          Text('Personalize the look and feel of your workspace.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill('CUSTOM'),
      ]),
      SizedBox(height: 17),
      Text('ACCENT COLOR', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
      SizedBox(height: 9),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final option in options)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => controller.setAccentPreset(option.$1),
            child: AnimatedContainer(
              duration: Duration(milliseconds: 140),
              padding: EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: controller.accentPreset == option.$1 ? option.$3.withValues(alpha: .12) : panel2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: controller.accentPreset == option.$1 ? option.$3 : line, width: controller.accentPreset == option.$1 ? 1.5 : 1),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 15, height: 15, decoration: BoxDecoration(color: option.$3, shape: BoxShape.circle)),
                SizedBox(width: 7),
                Text(option.$2, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
                if (controller.accentPreset == option.$1) ...[
                  SizedBox(width: 5),
                  Icon(Icons.check_rounded, size: 14, color: option.$3),
                ],
              ]),
            ),
          ),
      ]),
      SizedBox(height: 17),
      Row(children: [
        Expanded(child: Text('TEXT SIZE', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1))),
        Text('${(controller.fontScale * 100).round()}%', style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w800)),
      ]),
      Slider(
        value: controller.fontScale,
        min: .9,
        max: 1.2,
        divisions: 6,
        label: '${(controller.fontScale * 100).round()}%',
        onChanged: controller.setFontScale,
      ),
      SizedBox(height: 5),
      Row(children: [
        Expanded(child: Text('CORNER ROUNDNESS', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1))),
        Text('${controller.cornerRadius.round()} px', style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w800)),
      ]),
      Slider(
        value: controller.cornerRadius,
        min: 10,
        max: 24,
        divisions: 7,
        label: '${controller.cornerRadius.round()} px',
        onChanged: controller.setCornerRadius,
      ),
      SizedBox(height: 7),
      Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(uiRadius * .72), border: Border.all(color: line)),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: controller.compactLayout,
          onChanged: controller.setCompactLayout,
          activeThumbColor: accent,
          title: Text('Compact layout', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          subtitle: Text('Tighter spacing and smaller controls for a denser workspace.', style: TextStyle(color: muted, fontSize: 10)),
        ),
      ),
      SizedBox(height: 12),
      Container(
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(color: panel2.withValues(alpha: .65), borderRadius: BorderRadius.circular(uiRadius * .72), border: Border.all(color: line)),
        child: Row(children: [
          Container(width: 34, height: 34, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(uiRadius * .45)), child: Icon(Icons.edit_note_rounded, color: _activePalette.dark ? bg : Colors.white, size: 20)),
          SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Live style preview', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
            Text('Your selections update across the app and are saved automatically.', style: TextStyle(color: muted, fontSize: 9)),
          ])),
          Icon(Icons.check_circle_rounded, color: mint),
        ]),
      ),
    ]));
  }

  Widget _themeOption(String id, String title, String subtitle, Color swatch, Color surface) {
    final active = widget.controller.themePreset == id;
    return Expanded(child: InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => widget.controller.setThemePreset(id),
      child: AnimatedContainer(
        duration: Duration(milliseconds: 160),
        padding: EdgeInsets.all(11),
        decoration: BoxDecoration(color: active ? accent.withValues(alpha: .1) : panel2, borderRadius: BorderRadius.circular(uiRadius * .9), border: Border.all(color: active ? accent : line, width: active ? 1.5 : 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 42, decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)), child: Row(children: [
            SizedBox(width: 10),
            Container(width: 16, height: 16, decoration: BoxDecoration(color: swatch, borderRadius: BorderRadius.circular(5))),
            SizedBox(width: 7),
            Expanded(child: Container(height: 5, decoration: BoxDecoration(color: swatch.withValues(alpha: .25), borderRadius: BorderRadius.circular(5)))),
            SizedBox(width: 10),
          ])),
          SizedBox(height: 10),
          Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
          SizedBox(height: 3),
          Text(subtitle, style: TextStyle(fontSize: 9, color: muted), maxLines: 2),
          if (active) Padding(padding: EdgeInsets.only(top: 7), child: Row(children: [Icon(Icons.check_circle_rounded, size: 13, color: accent), SizedBox(width: 4), Text('Selected', style: TextStyle(fontSize: 9, color: accent, fontWeight: FontWeight.w800))])),
        ]),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: EdgeInsets.all(22), children: [
    _Intro(eyebrow: 'PREFERENCES', title: 'Make this space yours.', subtitle: 'A calm workspace for notes, numbers and everyday planning.'),
    SizedBox(height: 17),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.palette_outlined, color: accent), SizedBox(width: 10), Text('Appearance', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 6),
      Text('Choose a clean white look or a softer eye-comfort palette for long sessions.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
      SizedBox(height: 13),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _themeOption('paper', 'Paper White', 'Bright and minimal', Color(0xFF485CB8), Color(0xFFFFFFFF)),
        SizedBox(width: 9),
        _themeOption('eye', 'Eye Comfort', 'Soft sage · lower glare', Color(0xFF52775B), Color(0xFFFAFCF7)),
        SizedBox(width: 9),
        _themeOption('midnight', 'Midnight', 'Deep, muted contrast', Color(0xFFC0D2B5), Color(0xFF141E18)),
      ]),
    ])),
    SizedBox(height: 12),
    _designStudio(),
    SizedBox(height: 12),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.sync_rounded, color: mint), SizedBox(width: 10), Text('Save & sync', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 9),
      Row(children: [
        Icon(Icons.save_outlined, color: mint, size: 18), SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Automatic device save', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text(widget.controller.saveStatus, style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill('ON'),
      ]),
      Divider(color: line, height: 22),
      Row(children: [
        Icon(Icons.cloud_done_outlined, color: widget.controller.supabaseEmail == null ? muted : mint, size: 18), SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Cross-device sync', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text(widget.controller.supabaseEmail == null ? 'Connect an account from the profile icon.' : widget.controller.cloudSaveStatus, style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill(widget.controller.supabaseEmail == null ? 'LOCAL' : 'SYNC ON'),
      ]),
      SizedBox(height: 8),
      Text('Notes, reminders and spreadsheets are saved locally first. When an account is connected, changes sync automatically.', style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
    ])),
    SizedBox(height: 12),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.tune_rounded, color: accent), SizedBox(width: 10), Text('Workspace', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 12),
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.edit_note_rounded, color: mint)), SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Autosave while typing', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text('Changes are written to this device automatically.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        Icon(Icons.check_circle_rounded, color: mint),
      ]),
      SizedBox(height: 13),
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.grid_on_rounded, color: mint)), SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Spreadsheet formulas', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text('SUM, AVERAGE, MIN, MAX, COUNT and cell references.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill('READY'),
      ]),
      SizedBox(height: 13),
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.notifications_active_outlined, color: mint)), SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reminders', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text('Local notifications for note-linked reminders.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        Icon(Icons.check_circle_rounded, color: mint),
      ]),
    ])),
    SizedBox(height: 12),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.backup_outlined, color: accent), SizedBox(width: 10), Text('Backup & restore', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 7),
      Text('Export or restore your notes, reminders and workbooks as one JSON backup.', style: TextStyle(color: muted, fontSize: 10)),
      SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: await widget.controller.exportBackup())); widget.onMessage('Backup copied to clipboard.'); }, icon: Icon(Icons.copy_rounded), label: Text('Copy backup')),
        OutlinedButton.icon(onPressed: _restore, icon: Icon(Icons.restore_rounded), label: Text('Restore backup')),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              final shown =
                  await NotificationService.instance.showTestNotification();
              widget.onMessage(
                shown
                    ? 'Test notification sent. Check this device’s sound and notification settings.'
                    : 'Notifications are disabled. Allow them in system settings.',
              );
            } catch (error) {
              widget.onMessage('Notification error: $error');
            }
          },
          icon: Icon(Icons.notifications_active_outlined),
          label: Text('Test reminder'),
        ),
      ]),
    ])),
    SizedBox(height: 16),
    Center(child: Text('Developer: N Tech', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1.1))),
  ]);
}

class _Intro extends StatelessWidget {
  const _Intro({required this.eyebrow, required this.title, required this.subtitle});
  final String eyebrow, title, subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(eyebrow, style: TextStyle(color: mint, fontSize: 9, letterSpacing: 1.6, fontWeight: FontWeight.w900)),
    const SizedBox(height: 6),
    Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: -.5)),
    const SizedBox(height: 4),
    Text(subtitle, style: TextStyle(color: muted, fontSize: 11)),
  ]);
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(30)),
    child: Text(text, style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w800)),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 58, height: 58, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(18)), child: Icon(icon, color: accent, size: 28)),
      const SizedBox(height: 13),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      const SizedBox(height: 5),
      Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
    ]),
  ));
}
)
        .firstMatch(address.toUpperCase());
    if (match == null) return (1, 1);
    return (_columnNumber(match.group(1)!), int.parse(match.group(2)!));
  }

  (int, int, int, int) _selectionBounds() {
    final first = _coordinates(_selectionAnchor);
    final last = _coordinates(_selectionExtent);
    return (
      first.$1 < last.$1 ? first.$1 : last.$1,
      first.$2 < last.$2 ? first.$2 : last.$2,
      first.$1 > last.$1 ? first.$1 : last.$1,
      first.$2 > last.$2 ? first.$2 : last.$2,
    );
  }

  List<String> _selectedAddresses() {
    final bounds = _selectionBounds();
    final width = bounds.$3 - bounds.$1 + 1;
    final height = bounds.$4 - bounds.$2 + 1;
    if (width * height > 10000) return [_selectedCell];
    return [
      for (var row = bounds.$2; row <= bounds.$4; row++)
        for (var column = bounds.$1; column <= bounds.$3; column++)
          _address(column, row),
    ];
  }

  bool _isAddressSelected(String address) {
    final position = _coordinates(address);
    final bounds = _selectionBounds();
    return position.$1 >= bounds.$1 &&
        position.$1 <= bounds.$3 &&
        position.$2 >= bounds.$2 &&
        position.$2 <= bounds.$4;
  }

  void _selectWholeRow(int row) {
    setState(() {
      _selectedCell = _address(1, row);
      _selectionAnchor = _address(1, row);
      _selectionExtent = _address(_columnCount, row);
      _nameBox.text = _selectedCell;
      _syncFormula();
    });
    _gridFocus.requestFocus();
  }

  void _selectWholeColumn(int column) {
    setState(() {
      _selectedCell = _address(column, 1);
      _selectionAnchor = _address(column, 1);
      _selectionExtent = _address(column, _rowCount);
      _nameBox.text = _selectedCell;
      _syncFormula();
    });
    _gridFocus.requestFocus();
  }

  void _selectAllCells() {
    setState(() {
      _selectedCell = 'A1';
      _selectionAnchor = 'A1';
      _selectionExtent = _address(_columnCount, _rowCount);
      _nameBox.text = 'A1';
      _syncFormula();
    });
    _gridFocus.requestFocus();
  }

  void _beginRangeDrag(String address, SpreadsheetBook book) {
    _dragSelecting = true;
    _selectCell(address, book);
  }

  void _updateSelectionFromGlobal(Offset globalPosition) {
    if (!_dragSelecting) return;
    final renderObject = _gridKey.currentContext?.findRenderObject();
    if (renderObject is! RenderBox) return;
    final local = renderObject.globalToLocal(globalPosition);
    if (local.dx < 48 || local.dy < 36) return;
    final column = (((local.dx - 48) / 136).floor() + 1)
        .clamp(1, _columnCount)
        .toInt();
    final row = (((local.dy - 36) / 36).floor() + 1)
        .clamp(1, _rowCount)
        .toInt();
    final address = _address(column, row);
    if (address == _selectionExtent) return;
    final book = _book;
    if (book == null) return;
    setState(() {
      _selectionExtent = address;
      _selectedCell = address;
      _nameBox.text = address;
      final value = book.cells[address] ?? '';
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
  }

  void _ensureGridSize() {
    final book = _book;
    if (book == null) return;
    for (final address in book.cells.keys) {
      final position = _coordinates(address);
      if (position.$1 > _columnCount) _columnCount = position.$1 + 5;
      if (position.$2 > _rowCount) _rowCount = position.$2 + 20;
    }
  }

  _SheetSnapshot? _snapshot() {
    final book = _book;
    return book == null ? null : _SheetSnapshot.fromBook(book);
  }

  void _pushHistory(List<_SheetSnapshot> stack, _SheetSnapshot snapshot) {
    stack.add(snapshot);
    if (stack.length > 100) stack.removeAt(0);
  }

  void _commitSnapshot(_SheetSnapshot? before) {
    if (before == null) return;
    final after = _snapshot();
    if (after != null && !before.sameAs(after)) {
      _pushHistory(_undoStack, before);
      _redoStack.clear();
    }
  }

  void _commitFormulaEdit() {
    _commitSnapshot(_formulaBefore);
    _formulaBefore = null;
  }

  void _undo() {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    if (_undoStack.isEmpty) return;
    final current = _snapshot();
    final previous = _undoStack.removeLast();
    if (current != null) _pushHistory(_redoStack, current);
    widget.controller.restoreSpreadsheetSnapshot(
      book.id,
      previous.cells,
      previous.styles,
    );
    setState(_syncFormula);
  }

  void _redo() {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    if (_redoStack.isEmpty) return;
    final current = _snapshot();
    final next = _redoStack.removeLast();
    if (current != null) _pushHistory(_undoStack, current);
    widget.controller.restoreSpreadsheetSnapshot(
      book.id,
      next.cells,
      next.styles,
    );
    setState(_syncFormula);
  }

  void _applyStyle(String key, dynamic value) {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    final before = _snapshot();
    widget.controller.updateSpreadsheetStyle(
      book.id,
      _selectedCell,
      {key: value},
    );
    if (before != null) {
      _pushHistory(_undoStack, before);
      _redoStack.clear();
    }
  }

  bool _styleEnabled(String key) =>
      _book?.cellStyles[_selectedCell]?[key] == true;

  void _sortRows({required bool descending}) {
    final book = _book;
    if (book == null) return;
    _commitFormulaEdit();
    _finishEditing();
    final populated = <int>[];
    var lastRow = 1;
    var lastColumn = 1;
    for (final address in {...book.cells.keys, ...book.cellStyles.keys}) {
      final position = _coordinates(address);
      if (position.$2 > lastRow) lastRow = position.$2;
      if (position.$1 > lastColumn) lastColumn = position.$1;
    }
    if (lastRow < 3) return;
    for (var row = 2; row <= lastRow; row++) {
      populated.add(row);
    }
    final sortColumn = _coordinates(_selectedCell).$1;
    String sortAddress(int row) => _address(sortColumn, row);
    populated.sort((a, b) {
      final av = book.cells[sortAddress(a)] ?? '';
      final bv = book.cells[sortAddress(b)] ?? '';
      final an = double.tryParse(av.replaceAll(',', '').trim());
      final bn = double.tryParse(bv.replaceAll(',', '').trim());
      final comparison = an != null && bn != null
          ? an.compareTo(bn)
          : av.toLowerCase().compareTo(bv.toLowerCase());
      return descending ? -comparison : comparison;
    });

    final before = _snapshot();
    final sortedCells = Map<String, String>.from(book.cells)
      ..removeWhere((address, _) => _coordinates(address).$2 >= 2);
    final sortedStyles = <String, Map<String, dynamic>>{
      for (final entry in book.cellStyles.entries)
        if (_coordinates(entry.key).$2 < 2)
          entry.key: Map<String, dynamic>.from(entry.value),
    };
    for (var index = 0; index < populated.length; index++) {
      final destinationRow = index + 2;
      final sourceRow = populated[index];
      for (var column = 1; column <= lastColumn; column++) {
        final sourceAddress = _address(column, sourceRow);
        final destinationAddress = _address(column, destinationRow);
        final value = book.cells[sourceAddress];
        if (value != null && value.isNotEmpty) {
          sortedCells[destinationAddress] = value;
        }
        final style = book.cellStyles[sourceAddress];
        if (style != null && style.isNotEmpty) {
          sortedStyles[destinationAddress] = Map<String, dynamic>.from(style);
        }
      }
    }
    widget.controller.restoreSpreadsheetSnapshot(
      book.id,
      sortedCells,
      sortedStyles,
    );
    if (before != null) {
      _pushHistory(_undoStack, before);
      _redoStack.clear();
    }
    setState(_syncFormula);
  }

  List<List<String>> _parseDelimited(String raw) {
    final firstLine = raw.split(RegExp(r'[\r\n]')).first;
    final delimiter = firstLine.contains('\t') ? '\t' : ',';
    final rows = <List<String>>[];
    var row = <String>[];
    var value = StringBuffer();
    var quoted = false;
    for (var index = 0; index < raw.length; index++) {
      final character = raw[index];
      if (character == '"') {
        if (quoted && index + 1 < raw.length && raw[index + 1] == '"') {
          value.write('"');
          index++;
        } else {
          quoted = !quoted;
        }
      } else if (!quoted && character == delimiter) {
        row.add(value.toString());
        value = StringBuffer();
      } else if (!quoted && (character == '\n' || character == '\r')) {
        if (character == '\r' &&
            index + 1 < raw.length &&
            raw[index + 1] == '\n') {
          index++;
        }
        row.add(value.toString());
        value = StringBuffer();
        rows.add(row);
        row = <String>[];
      } else {
        value.write(character);
      }
    }
    row.add(value.toString());
    if (row.length > 1 || row.first.isNotEmpty || rows.isEmpty) {
      rows.add(row);
    }
    while (rows.length > 1 && rows.last.every((cell) => cell.isEmpty)) {
      rows.removeLast();
    }
    return rows;
  }

  Future<void> _exportCsv() async {
    final book = _book;
    if (book == null) return;
    var lastRow = 1;
    var lastColumn = 1;
    for (final address in book.cells.keys) {
      final position = _coordinates(address);
      if (position.$2 > lastRow) lastRow = position.$2;
      if (position.$1 > lastColumn) lastColumn = position.$1;
    }
    final output = StringBuffer();
    for (var row = 1; row <= lastRow; row++) {
      final values = <String>[];
      for (var column = 1; column <= lastColumn; column++) {
        final raw = book.cells[_address(column, row)] ?? '';
        values.add('"${raw.replaceAll('"', '""')}"');
      }
      output.writeln(values.join(','));
    }
    await Clipboard.setData(ClipboardData(text: output.toString()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('CSV copied. Paste it into Excel or Google Sheets.')),
      );
    }
  }

  void _syncFormula() {
    final book = _book;
    if (book == null) {
      _formula.clear();
      return;
    }
    final value = book.cells[_selectedCell] ?? '';
    _formula.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _selectCell(String address, SpreadsheetBook book) {
    _commitFormulaEdit();
    if (_editingCell != null) _finishEditing();
    setState(() {
      _selectedCell = address;
      _nameBox.text = address;
      final value = book.cells[address] ?? '';
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
    _gridFocus.requestFocus();
  }

  void _startEditing({String? initialValue}) {
    final book = _book;
    if (book == null) return;
    _editBefore ??= _snapshot();
    final address = _selectedCell;
    final value = initialValue ?? book.cells[address] ?? '';
    setState(() {
      _editingCell = address;
      _cellEditor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    });
    if (initialValue != null) _applyFormula(initialValue);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editingCell != address) return;
      _cellFocus.requestFocus();
      _cellEditor.selection = TextSelection.collapsed(
        offset: _cellEditor.text.length,
      );
    });
  }

  void _finishEditing({bool moveDown = false}) {
    if (_editingCell == null) return;
    final before = _editBefore;
    _editBefore = null;
    setState(() => _editingCell = null);
    _commitSnapshot(before);
    if (moveDown) {
      _moveSelection(0, 1);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _gridFocus.requestFocus();
    });
  }

  void _applyFormula(String value) {
    final book = _book;
    if (book == null) return;
    if (_editingCell == _selectedCell && _cellEditor.text != value) {
      _cellEditor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    widget.controller.updateSpreadsheetCell(book.id, _selectedCell, value, notify: false);
  }

  void _onCellChanged(String value) {
    if (_formula.text != value) {
      _formula.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    _applyFormula(value);
  }

  void _setSelectedValue(String value) {
    final before = _snapshot();
    _formula.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    _applyFormula(value);
    if (_editingCell == _selectedCell) {
      _cellEditor.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
    }
    _commitSnapshot(before);
  }

  void _moveSelection(int columnDelta, int rowDelta) {
    final position = _coordinates(_selectedCell);
    var column = position.$1 + columnDelta;
    var row = position.$2 + rowDelta;
    if (column < 1) column = 1;
    if (row < 1) row = 1;
    if (column > _columnCount || row > _rowCount) {
      setState(() {
        if (column > _columnCount) _columnCount = column + 5;
        if (row > _rowCount) _rowCount = row + 20;
      });
    }
    final book = _book;
    if (book == null) return;
    _finishEditing();
    _selectCell(_address(column, row), book);
  }

  void _autoSum() {
    final book = _book;
    if (book == null) {
      return;
    }
    final position = _coordinates(_selectedCell);

    bool isNumberOrFormula(String address) {
      final value = (book.cells[address] ?? '').trim();
      return value.startsWith('=') ||
          double.tryParse(value.replaceAll(',', '')) != null;
    }

    String? rangeFormula(int column, int row, {required bool vertical}) {
      final current = vertical ? row - 1 : column - 1;
      if (current < 1) {
        return null;
      }
      var start = current;
      bool occupied(int index) => isNumberOrFormula(
            vertical ? _address(column, index) : _address(index, row),
          );
      if (!occupied(current)) {
        return null;
      }
      while (start > 1 && occupied(start - 1)) {
        start--;
      }
      final first = vertical ? _address(column, start) : _address(start, row);
      final last = vertical ? _address(column, current) : _address(current, row);
      return '=SUM($first:$last)';
    }

    final formula = rangeFormula(position.$1, position.$2, vertical: true) ??
        rangeFormula(position.$1, position.$2, vertical: false);
    if (formula == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select a blank cell directly below or beside numbers to use AutoSum.'),
        ),
      );
      return;
    }
    _setSelectedValue(formula);
    _gridFocus.requestFocus();
  }

  Future<void> _cutSelectedCell() async {
    await _copySelectedCell();
    _setSelectedValue('');
  }

  Future<void> _copySelectedCell() async {
    final book = _book;
    if (book == null) return;
    await Clipboard.setData(
      ClipboardData(text: book.cells[_selectedCell] ?? ''),
    );
  }

  Future<void> _pasteCells() async {
    final book = _book;
    if (book == null) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text;
    if (raw == null || raw.isEmpty) return;
    final rows = _parseDelimited(raw);
    if (rows.isEmpty) return;
    final origin = _coordinates(_selectedCell);
    final changes = <String, String>{};
    for (var row = 0; row < rows.length; row++) {
      for (var column = 0; column < rows[row].length; column++) {
        changes[_address(origin.$1 + column, origin.$2 + row)] =
            rows[row][column];
      }
    }
    if (changes.isEmpty) return;
    final before = _snapshot();
    widget.controller.updateSpreadsheetCells(book.id, changes);
    setState(() {
      final lastColumn = origin.$1 +
          rows.fold<int>(
            0,
            (maximum, row) =>
                row.length > maximum ? row.length : maximum,
          ) -
          1;
      final lastRow = origin.$2 + rows.length - 1;
      if (lastColumn > _columnCount) _columnCount = lastColumn + 5;
      if (lastRow > _rowCount) _rowCount = lastRow + 20;
      _formula.text = changes[_selectedCell] ?? '';
    });
    _commitSnapshot(before);
  }

  KeyEventResult _handleGridKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _editingCell != null) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final control = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;

    if (control && key == LogicalKeyboardKey.keyC) {
      unawaited(_copySelectedCell());
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyX) {
      unawaited(_cutSelectedCell());
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyV) {
      unawaited(_pasteCells());
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyZ) {
      _undo();
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyY) {
      _redo();
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyB) {
      _applyStyle('bold', !_styleEnabled('bold'));
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyI) {
      _applyStyle('italic', !_styleEnabled('italic'));
      return KeyEventResult.handled;
    }
    if (control && key == LogicalKeyboardKey.keyS) {
      unawaited(widget.controller.flushLocalSave().catchError((_) {}));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _moveSelection(0, shift ? -1 : 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.tab) {
      _moveSelection(shift ? -1 : 1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _moveSelection(0, -1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      _moveSelection(0, 1);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowLeft) {
      _moveSelection(-1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight) {
      _moveSelection(1, 0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f2) {
      _startEditing();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.delete ||
        key == LogicalKeyboardKey.backspace) {
      _setSelectedValue('');
      return KeyEventResult.handled;
    }

    final character = event.character;
    if (!control &&
        !HardwareKeyboard.instance.isAltPressed &&
        character != null &&
        character.isNotEmpty &&
        character.runes.every((rune) => rune >= 32)) {
      _startEditing(initialValue: character);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Future<void> _newBook() async {
    final name = TextEditingController(text: 'New spreadsheet');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create spreadsheet'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Spreadsheet name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok == true && name.text.trim().isNotEmpty) {
      final book = widget.controller.createSpreadsheet(
        title: name.text.trim(),
      );
      _undoStack.clear();
      _redoStack.clear();
      _editBefore = null;
      _formulaBefore = null;
      setState(() {
        _bookId = book.id;
        _selectedCell = 'A1';
        _nameBox.text = 'A1';
        _editingCell = null;
        _rowCount = 100;
        _columnCount = 26;
        _formula.clear();
      });
    }
    name.dispose();
  }

  Future<void> _renameBook(SpreadsheetBook book) async {
    final name = TextEditingController(text: book.title);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename spreadsheet'),
        content: TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      widget.controller.renameSpreadsheet(book.id, name.text);
    }
    name.dispose();
  }

  String _formattedCell(
    SpreadsheetBook book,
    SpreadsheetEngine engine,
    String address,
  ) {
    final style = book.cellStyles[address];
    final format = style?['format']?.toString() ?? 'general';
    final raw = engine.display(address);
    if (format == 'general' || raw.isEmpty || raw == '#ERROR') return raw;
    try {
      final number = engine.evaluate(address);
      return switch (format) {
        'number' => NumberFormat('#,##0.00').format(number),
        'currency' => NumberFormat.currency(
            locale: 'en_US',
            symbol: '৳',
            decimalDigits: 2,
          ).format(number),
        'percent' => NumberFormat.percentPattern('en_US').format(number),
        'date' => DateFormat('dd MMM yyyy').format(
            DateTime(1899, 12, 30).add(Duration(days: number.floor())),
          ),
        _ => raw,
      };
    } catch (_) {
      return raw;
    }
  }

  Color _styleColor(dynamic value, Color fallback) {
    if (value is num) return Color(value.toInt());
    return fallback;
  }

  Widget _cell(SpreadsheetBook book, SpreadsheetEngine engine, String address) {
    final selected = address == _selectedCell;
    final editing = _editingCell == address;
    final style = book.cellStyles[address] ?? const <String, dynamic>{};
    final shown = _formattedCell(book, engine, address);
    final background = _styleColor(style['background'], panel);
    final textColor = _styleColor(
      style['foreground'],
      shown == '#ERROR' ? const Color(0xFFC65D66) : fg,
    );
    final alignment = switch (style['align']?.toString()) {
      'center' => Alignment.center,
      'right' => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _selectCell(address, book),
      onDoubleTap: () {
        _selectCell(address, book);
        _startEditing();
      },
      child: Container(
        width: 136,
        height: 36,
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: 7),
        decoration: BoxDecoration(
          color: selected ? Color.alphaBlend(accent.withValues(alpha: .13), background) : background,
          border: selected ? Border.all(color: accent, width: 1.4) : null,
        ),
        child: editing
            ? TextField(
                key: ValueKey('sheet-cell-$address'),
                controller: _cellEditor,
                focusNode: _cellFocus,
                autofocus: true,
                maxLines: 1,
                onChanged: _onCellChanged,
                onSubmitted: (_) => _finishEditing(moveDown: true),
                textInputAction: TextInputAction.done,
                textAlign: style['align'] == 'center'
                    ? TextAlign.center
                    : style['align'] == 'right'
                        ? TextAlign.right
                        : TextAlign.left,
                style: TextStyle(
                  fontSize: 12,
                  color: textColor,
                  fontWeight: style['bold'] == true ? FontWeight.w800 : FontWeight.normal,
                  fontStyle: style['italic'] == true ? FontStyle.italic : FontStyle.normal,
                ),
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
              )
            : Text(
                shown,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: style['align'] == 'center'
                    ? TextAlign.center
                    : style['align'] == 'right'
                        ? TextAlign.right
                        : TextAlign.left,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: style['bold'] == true
                      ? FontWeight.w800
                      : selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                  fontStyle: style['italic'] == true
                      ? FontStyle.italic
                      : FontStyle.normal,
                  color: textColor,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    if (book == null) {
      return Center(
        child: FilledButton.icon(
          onPressed: _newBook,
          icon: const Icon(Icons.add),
          label: const Text('Create spreadsheet'),
        ),
      );
    }
    _ensureGridSize();
    final engine = SpreadsheetEngine(book.cells);
    final controller = widget.controller;
    final cloudConnected = controller.supabaseEmail != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: mint.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.grid_on_rounded, color: mint),
              ),
              SizedBox(
                width: 210,
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: book.id,
                    isExpanded: true,
                    items: controller.spreadsheets
                        .map(
                          (item) => DropdownMenuItem(
                            value: item.id,
                            child: Text(
                              item.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      _commitFormulaEdit();
                      _finishEditing();
                      _undoStack.clear();
                      _redoStack.clear();
                      _editBefore = null;
                      _formulaBefore = null;
                      setState(() {
                        _bookId = value;
                        _selectedCell = 'A1';
                        _nameBox.text = 'A1';
                        _editingCell = null;
                        _syncFormula();
                        _ensureGridSize();
                      });
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Rename spreadsheet',
                onPressed: () => _renameBook(book),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Add spreadsheet',
                onPressed: _newBook,
                icon: Icon(Icons.add_box_outlined, color: accent),
              ),
              IconButton(
                tooltip: 'Delete spreadsheet',
                onPressed: controller.spreadsheets.length <= 1
                    ? null
                    : () {
                        controller.deleteSpreadsheet(book.id);
                        _undoStack.clear();
                        _redoStack.clear();
                        _editBefore = null;
                        _formulaBefore = null;
                        setState(() {
                          _bookId = controller.spreadsheets.first.id;
                          _selectedCell = 'A1';
                          _nameBox.text = 'A1';
                          _editingCell = null;
                          _syncFormula();
                          _ensureGridSize();
                        });
                      },
                icon: const Icon(Icons.delete_outline_rounded),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => setState(() => _rowCount += 100),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('100 rows'),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() => _columnCount += 5),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text('5 columns'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 3,
            runSpacing: 3,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              IconButton(
                tooltip: 'Undo',
                onPressed: _undoStack.isEmpty ? null : _undo,
                icon: const Icon(Icons.undo_rounded, size: 19),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: _redoStack.isEmpty ? null : _redo,
                icon: const Icon(Icons.redo_rounded, size: 19),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Bold',
                onPressed: () => _applyStyle('bold', !_styleEnabled('bold')),
                color: _styleEnabled('bold') ? accent : muted,
                icon: const Icon(Icons.format_bold_rounded, size: 20),
              ),
              IconButton(
                tooltip: 'Italic',
                onPressed: () => _applyStyle('italic', !_styleEnabled('italic')),
                color: _styleEnabled('italic') ? accent : muted,
                icon: const Icon(Icons.format_italic_rounded, size: 20),
              ),
              PopupMenuButton<String>(
                tooltip: 'Cell alignment',
                onSelected: (value) => _applyStyle('align', value),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'left', child: Text('Align left')),
                  PopupMenuItem(value: 'center', child: Text('Align center')),
                  PopupMenuItem(value: 'right', child: Text('Align right')),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(Icons.format_align_left_rounded, color: muted, size: 19),
                ),
              ),
              PopupMenuButton<int>(
                tooltip: 'Cell background',
                onSelected: (value) => _applyStyle('background', value == -1 ? null : value),
                itemBuilder: (context) => [
                  for (final color in const [
                    0xFFFFFFFF,
                    0xFFE8F5E9,
                    0xFFFFF3CD,
                    0xFFDDEBFF,
                    0xFFFCE4EC,
                    0xFFEDE7F6,
                    0xFF263238,
                  ])
                    PopupMenuItem<int>(
                      value: color,
                      child: Row(
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: Color(color),
                              shape: BoxShape.circle,
                              border: Border.all(color: line),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('Apply fill'),
                        ],
                      ),
                    ),
                  const PopupMenuDivider(),
                  const PopupMenuItem<int>(
                    value: -1,
                    child: Text('Clear fill'),
                  ),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(Icons.format_color_fill_rounded, color: muted, size: 19),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Number format',
                onSelected: (value) => _applyStyle(
                  'format',
                  value == 'general' ? null : value,
                ),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'general', child: Text('Automatic')),
                  PopupMenuItem(value: 'number', child: Text('Number (1,234.00)')),
                  PopupMenuItem(value: 'currency', child: Text('Currency (৳)')),
                  PopupMenuItem(value: 'percent', child: Text('Percent (25%)')),
                  PopupMenuItem(value: 'date', child: Text('Date')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.numbers_rounded, color: muted, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        'Format',
                        style: TextStyle(fontSize: 11, color: fg),
                      ),
                      Icon(Icons.arrow_drop_down_rounded, color: muted, size: 16),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Sort rows by selected column',
                onSelected: (value) => _sortRows(descending: value == 'desc'),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'asc', child: Text('Sort A → Z / low → high')),
                  PopupMenuItem(value: 'desc', child: Text('Sort Z → A / high → low')),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sort_rounded, color: muted, size: 18),
                      const SizedBox(width: 4),
                      Text('Sort', style: TextStyle(fontSize: 11, color: fg)),
                    ],
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _autoSum,
                icon: const Icon(Icons.functions_rounded, size: 16),
                label: const Text('AutoSum'),
              ),
              OutlinedButton.icon(
                onPressed: _pasteCells,
                icon: const Icon(Icons.file_download_outlined, size: 16),
                label: const Text('Paste CSV'),
              ),
              OutlinedButton.icon(
                onPressed: _exportCsv,
                icon: const Icon(Icons.file_upload_outlined, size: 16),
                label: const Text('Copy CSV'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Panel(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  child: TextField(
                    controller: _nameBox,
                    textAlign: TextAlign.center,
                    onSubmitted: (value) {
                      final address = value.trim().toUpperCase();
                      if (!RegExp(r'^[A-Z]{1,3}[1-9][0-9]*$')
                          .hasMatch(address)) {
                        return;
                      }
                      final position = _coordinates(address);
                      setState(() {
                        if (position.$1 > _columnCount) {
                          _columnCount = position.$1 + 5;
                        }
                        if (position.$2 > _rowCount) {
                          _rowCount = position.$2 + 20;
                        }
                      });
                      final current = _book;
                      if (current != null) _selectCell(address, current);
                    },
                    decoration: const InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 8),
                    ),
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                    ),
                  ),
                ),
                Container(width: 1, height: 27, color: line),
                const SizedBox(width: 9),
                Icon(Icons.functions_rounded, color: mint, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _formula,
                    onTap: () => _formulaBefore ??= _snapshot(),
                    onChanged: _applyFormula,
                    onSubmitted: (value) {
                      _applyFormula(value);
                      _commitFormulaEdit();
                      _gridFocus.requestFocus();
                    },
                    onEditingComplete: _commitFormulaEdit,
                    decoration: const InputDecoration(
                      hintText: 'Type a value or formula, e.g. =SUM(B2:B8)',
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                    style: TextStyle(fontSize: 12, color: fg),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          Expanded(
            child: Focus(
              focusNode: _gridFocus,
              onKeyEvent: _handleGridKey,
              child: _Panel(
                padding: EdgeInsets.zero,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SingleChildScrollView(
                    controller: _vertical,
                    child: SingleChildScrollView(
                      controller: _horizontal,
                      scrollDirection: Axis.horizontal,
                      child: Table(
                        defaultColumnWidth: const FixedColumnWidth(136),
                        columnWidths: const {0: FixedColumnWidth(48)},
                        border: TableBorder.all(color: line, width: .65),
                        children: [
                          TableRow(
                            children: [
                              Container(
                                height: 36,
                                color: panel2,
                                alignment: Alignment.center,
                                child: Icon(
                                  Icons.grid_view_rounded,
                                  size: 14,
                                  color: muted,
                                ),
                              ),
                              for (var column = 1;
                                  column <= _columnCount;
                                  column++)
                                Container(
                                  height: 36,
                                  color: panel2,
                                  alignment: Alignment.center,
                                  child: Text(
                                    _columnName(column),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: muted,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          for (var row = 1; row <= _rowCount; row++)
                            TableRow(
                              children: [
                                Container(
                                  height: 36,
                                  color: panel2,
                                  alignment: Alignment.center,
                                  child: Text(
                                    row.toString(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: muted,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                for (var column = 1;
                                    column <= _columnCount;
                                    column++)
                                  _cell(book, engine, _address(column, row)),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                controller.saveStatus == 'Saved on this device'
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_upload_outlined,
                color: controller.saveStatus == 'Saved on this device'
                    ? mint
                    : accent,
                size: 15,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  cloudConnected
                      ? '${controller.saveStatus} · ${controller.cloudSaveStatus}'
                      : '${controller.saveStatus} · Local autosave enabled',
                  style: TextStyle(color: muted, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '$_rowCount rows · $_columnCount columns',
                style: TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Enter: next row  ·  Tab: next column  ·  Ctrl+Z / Ctrl+Y: undo/redo  ·  Ctrl+B / Ctrl+I: style  ·  Ctrl+C / Ctrl+X / Ctrl+V: copy/cut/paste',
            style: TextStyle(color: muted, fontSize: 9),
          ),
          const SizedBox(height: 3),
          Text(
            'Formulas: =SUM(B2:B8) · =AVERAGE(B2:B8) · =MIN(B2:B8) · =MAX(B2:B8) · =COUNT(B2:B8) · =A1*2',
            style: TextStyle(color: muted, fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class SettingsWorkspace extends StatefulWidget {
  const SettingsWorkspace({super.key, required this.controller, required this.onMessage});
  final AppController controller;
  final ValueChanged<String> onMessage;
  @override
  State<SettingsWorkspace> createState() => _SettingsWorkspaceState();
}

class _SettingsWorkspaceState extends State<SettingsWorkspace> {
  Future<void> _restore() async {
    final input = TextEditingController();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: Text('Restore backup'),
      content: SizedBox(width: 480, child: TextField(controller: input, minLines: 6, maxLines: 10, decoration: InputDecoration(hintText: 'Paste your MR. Note backup JSON here...'))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Restore'))],
    ));
    if (ok == true) {
      try { await widget.controller.importBackup(input.text); widget.onMessage('Backup restored.'); }
      catch (e) { widget.onMessage('Could not restore backup: $e'); }
    }
    input.dispose();
  }

  Widget _designStudio() {
    const options = <(String, String, Color)>[
      ('blue', 'Ocean', Color(0xFF2876E8)),
      ('teal', 'Teal', Color(0xFF087F8C)),
      ('violet', 'Violet', Color(0xFF7754C8)),
      ('amber', 'Amber', Color(0xFFB97816)),
      ('rose', 'Rose', Color(0xFFC04471)),
      ('sage', 'Sage', Color(0xFF52775B)),
    ];
    final controller = widget.controller;
    return _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(uiRadius * .7)), child: Icon(Icons.tune_rounded, color: accent)),
        SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Design Studio', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          Text('Personalize the look and feel of your workspace.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill('CUSTOM'),
      ]),
      SizedBox(height: 17),
      Text('ACCENT COLOR', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
      SizedBox(height: 9),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final option in options)
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => controller.setAccentPreset(option.$1),
            child: AnimatedContainer(
              duration: Duration(milliseconds: 140),
              padding: EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: controller.accentPreset == option.$1 ? option.$3.withValues(alpha: .12) : panel2,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: controller.accentPreset == option.$1 ? option.$3 : line, width: controller.accentPreset == option.$1 ? 1.5 : 1),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 15, height: 15, decoration: BoxDecoration(color: option.$3, shape: BoxShape.circle)),
                SizedBox(width: 7),
                Text(option.$2, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg)),
                if (controller.accentPreset == option.$1) ...[
                  SizedBox(width: 5),
                  Icon(Icons.check_rounded, size: 14, color: option.$3),
                ],
              ]),
            ),
          ),
      ]),
      SizedBox(height: 17),
      Row(children: [
        Expanded(child: Text('TEXT SIZE', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1))),
        Text('${(controller.fontScale * 100).round()}%', style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w800)),
      ]),
      Slider(
        value: controller.fontScale,
        min: .9,
        max: 1.2,
        divisions: 6,
        label: '${(controller.fontScale * 100).round()}%',
        onChanged: controller.setFontScale,
      ),
      SizedBox(height: 5),
      Row(children: [
        Expanded(child: Text('CORNER ROUNDNESS', style: TextStyle(color: muted, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.1))),
        Text('${controller.cornerRadius.round()} px', style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w800)),
      ]),
      Slider(
        value: controller.cornerRadius,
        min: 10,
        max: 24,
        divisions: 7,
        label: '${controller.cornerRadius.round()} px',
        onChanged: controller.setCornerRadius,
      ),
      SizedBox(height: 7),
      Container(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(uiRadius * .72), border: Border.all(color: line)),
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: controller.compactLayout,
          onChanged: controller.setCompactLayout,
          activeThumbColor: accent,
          title: Text('Compact layout', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          subtitle: Text('Tighter spacing and smaller controls for a denser workspace.', style: TextStyle(color: muted, fontSize: 10)),
        ),
      ),
      SizedBox(height: 12),
      Container(
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(color: panel2.withValues(alpha: .65), borderRadius: BorderRadius.circular(uiRadius * .72), border: Border.all(color: line)),
        child: Row(children: [
          Container(width: 34, height: 34, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(uiRadius * .45)), child: Icon(Icons.edit_note_rounded, color: _activePalette.dark ? bg : Colors.white, size: 20)),
          SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Live style preview', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
            Text('Your selections update across the app and are saved automatically.', style: TextStyle(color: muted, fontSize: 9)),
          ])),
          Icon(Icons.check_circle_rounded, color: mint),
        ]),
      ),
    ]));
  }

  Widget _themeOption(String id, String title, String subtitle, Color swatch, Color surface) {
    final active = widget.controller.themePreset == id;
    return Expanded(child: InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () => widget.controller.setThemePreset(id),
      child: AnimatedContainer(
        duration: Duration(milliseconds: 160),
        padding: EdgeInsets.all(11),
        decoration: BoxDecoration(color: active ? accent.withValues(alpha: .1) : panel2, borderRadius: BorderRadius.circular(uiRadius * .9), border: Border.all(color: active ? accent : line, width: active ? 1.5 : 1)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(height: 42, decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: line)), child: Row(children: [
            SizedBox(width: 10),
            Container(width: 16, height: 16, decoration: BoxDecoration(color: swatch, borderRadius: BorderRadius.circular(5))),
            SizedBox(width: 7),
            Expanded(child: Container(height: 5, decoration: BoxDecoration(color: swatch.withValues(alpha: .25), borderRadius: BorderRadius.circular(5)))),
            SizedBox(width: 10),
          ])),
          SizedBox(height: 10),
          Text(title, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: fg)),
          SizedBox(height: 3),
          Text(subtitle, style: TextStyle(fontSize: 9, color: muted), maxLines: 2),
          if (active) Padding(padding: EdgeInsets.only(top: 7), child: Row(children: [Icon(Icons.check_circle_rounded, size: 13, color: accent), SizedBox(width: 4), Text('Selected', style: TextStyle(fontSize: 9, color: accent, fontWeight: FontWeight.w800))])),
        ]),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => ListView(padding: EdgeInsets.all(22), children: [
    _Intro(eyebrow: 'PREFERENCES', title: 'Make this space yours.', subtitle: 'A calm workspace for notes, numbers and everyday planning.'),
    SizedBox(height: 17),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.palette_outlined, color: accent), SizedBox(width: 10), Text('Appearance', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 6),
      Text('Choose a clean white look or a softer eye-comfort palette for long sessions.', style: TextStyle(color: muted, fontSize: 11, height: 1.5)),
      SizedBox(height: 13),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _themeOption('paper', 'Paper White', 'Bright and minimal', Color(0xFF485CB8), Color(0xFFFFFFFF)),
        SizedBox(width: 9),
        _themeOption('eye', 'Eye Comfort', 'Soft sage · lower glare', Color(0xFF52775B), Color(0xFFFAFCF7)),
        SizedBox(width: 9),
        _themeOption('midnight', 'Midnight', 'Deep, muted contrast', Color(0xFFC0D2B5), Color(0xFF141E18)),
      ]),
    ])),
    SizedBox(height: 12),
    _designStudio(),
    SizedBox(height: 12),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.sync_rounded, color: mint), SizedBox(width: 10), Text('Save & sync', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 9),
      Row(children: [
        Icon(Icons.save_outlined, color: mint, size: 18), SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Automatic device save', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text(widget.controller.saveStatus, style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill('ON'),
      ]),
      Divider(color: line, height: 22),
      Row(children: [
        Icon(Icons.cloud_done_outlined, color: widget.controller.supabaseEmail == null ? muted : mint, size: 18), SizedBox(width: 9),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Cross-device sync', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text(widget.controller.supabaseEmail == null ? 'Connect an account from the profile icon.' : widget.controller.cloudSaveStatus, style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill(widget.controller.supabaseEmail == null ? 'LOCAL' : 'SYNC ON'),
      ]),
      SizedBox(height: 8),
      Text('Notes, reminders and spreadsheets are saved locally first. When an account is connected, changes sync automatically.', style: TextStyle(color: muted, fontSize: 10, height: 1.5)),
    ])),
    SizedBox(height: 12),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.tune_rounded, color: accent), SizedBox(width: 10), Text('Workspace', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 12),
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.edit_note_rounded, color: mint)), SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Autosave while typing', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text('Changes are written to this device automatically.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        Icon(Icons.check_circle_rounded, color: mint),
      ]),
      SizedBox(height: 13),
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.grid_on_rounded, color: mint)), SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Spreadsheet formulas', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text('SUM, AVERAGE, MIN, MAX, COUNT and cell references.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        _Pill('READY'),
      ]),
      SizedBox(height: 13),
      Row(children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(11)), child: Icon(Icons.notifications_active_outlined, color: mint)), SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Reminders', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
          Text('Local notifications for note-linked reminders.', style: TextStyle(color: muted, fontSize: 10)),
        ])),
        Icon(Icons.check_circle_rounded, color: mint),
      ]),
    ])),
    SizedBox(height: 12),
    _Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(Icons.backup_outlined, color: accent), SizedBox(width: 10), Text('Backup & restore', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15))]),
      SizedBox(height: 7),
      Text('Export or restore your notes, reminders and workbooks as one JSON backup.', style: TextStyle(color: muted, fontSize: 10)),
      SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () async { await Clipboard.setData(ClipboardData(text: await widget.controller.exportBackup())); widget.onMessage('Backup copied to clipboard.'); }, icon: Icon(Icons.copy_rounded), label: Text('Copy backup')),
        OutlinedButton.icon(onPressed: _restore, icon: Icon(Icons.restore_rounded), label: Text('Restore backup')),
        OutlinedButton.icon(
          onPressed: () async {
            try {
              final shown =
                  await NotificationService.instance.showTestNotification();
              widget.onMessage(
                shown
                    ? 'Test notification sent. Check this device’s sound and notification settings.'
                    : 'Notifications are disabled. Allow them in system settings.',
              );
            } catch (error) {
              widget.onMessage('Notification error: $error');
            }
          },
          icon: Icon(Icons.notifications_active_outlined),
          label: Text('Test reminder'),
        ),
      ]),
    ])),
    SizedBox(height: 16),
    Center(child: Text('Developer: N Tech', style: TextStyle(color: muted, fontSize: 10, letterSpacing: 1.1))),
  ]);
}

class _Intro extends StatelessWidget {
  const _Intro({required this.eyebrow, required this.title, required this.subtitle});
  final String eyebrow, title, subtitle;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(eyebrow, style: TextStyle(color: mint, fontSize: 9, letterSpacing: 1.6, fontWeight: FontWeight.w900)),
    const SizedBox(height: 6),
    Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900, letterSpacing: -.5)),
    const SizedBox(height: 4),
    Text(subtitle, style: TextStyle(color: muted, fontSize: 11)),
  ]);
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(30)),
    child: Text(text, style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w800)),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.title, required this.subtitle});
  final IconData icon;
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 58, height: 58, decoration: BoxDecoration(color: panel2, borderRadius: BorderRadius.circular(18)), child: Icon(icon, color: accent, size: 28)),
      const SizedBox(height: 13),
      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
      const SizedBox(height: 5),
      Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
    ]),
  ));
}
