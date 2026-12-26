import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/google_sync_provider.dart';
import '../providers/job_provider.dart';
import '../providers/theme_provider.dart';
import '../services/notification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  NotificationPermissionStatus? _permissionStatus;
  bool _checkingPermissions = false;

  @override
  void initState() {
    super.initState();
    _loadPermissionStatus();
  }

  Future<void> _loadPermissionStatus() async {
    setState(() => _checkingPermissions = true);
    final status = await NotificationService.instance.getPermissionStatus();
    if (mounted) {
      setState(() {
        _permissionStatus = status;
        _checkingPermissions = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final syncProvider = context.watch<GoogleSyncProvider>();
    final jobProvider = context.watch<JobProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final lastSyncFormat = DateFormat('dd.MM.yyyy HH:mm');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ustawienia'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // === SEKCJA 1: GOOGLE CALENDAR API ===
          _SectionHeader(
            icon: Icons.calendar_month_rounded,
            title: 'Integracja z Google Calendar (API)',
          ),
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!syncProvider.isConfigured) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Wymagana konfiguracja OAuth',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'To APK zostało zbudowane bez sekretu GOOGLE_WEB_CLIENT_ID. '
                            'Dodaj go w GitHub Secrets oraz skonfiguruj OAuth w Google Cloud Console '
                            '(instrukcja poniżej), a następnie przebuduj APK.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (syncProvider.isSignedIn) ...[
                    Row(
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          color: theme.brightness == Brightness.dark
                              ? Colors.green.shade300
                              : Colors.green.shade700,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Połączono z Google',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                syncProvider.account?.email ?? '',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => syncProvider.disconnect(),
                          child: const Text('Odłącz'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Wybór kalendarza docelowego
                    if (syncProvider.calendars.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        key: ValueKey(syncProvider.selectedCalendarId),
                        initialValue: syncProvider.calendars.any(
                          (c) => c.id == syncProvider.selectedCalendarId,
                        )
                            ? syncProvider.selectedCalendarId
                            : syncProvider.calendars.first.id,
                        decoration: const InputDecoration(
                          labelText: 'Kalendarz docelowy',
                          prefixIcon: Icon(Icons.event_note_outlined),
                          border: OutlineInputBorder(),
                        ),
                        items: syncProvider.calendars
                            .map(
                              (cal) => DropdownMenuItem<String>(
                                value: cal.id,
                                child: Text(
                                  cal.isPrimary
                                      ? '${cal.name} (główny)'
                                      : cal.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (calId) {
                          if (calId == null) return;
                          final found = syncProvider.calendars.firstWhere(
                            (c) => c.id == calId,
                          );
                          syncProvider.selectCalendar(found);
                        },
                      ),
                      const SizedBox(height: 8),
                    ],

                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Automatyczna synchronizacja'),
                      subtitle: const Text(
                        'Wysyłaj zmiany od razu po zapisaniu/usunięciu zlecenia',
                      ),
                      value: syncProvider.autoSyncEnabled,
                      onChanged: syncProvider.setAutoSyncEnabled,
                    ),

                    if (syncProvider.lastSyncAt != null) ...[
                      Text(
                        'Ostatnia synchronizacja: ${lastSyncFormat.format(syncProvider.lastSyncAt!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],

                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: syncProvider.isSyncing
                                ? null
                                : () => syncProvider.syncNow(jobProvider),
                            icon: syncProvider.isSyncing
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded),
                            label: Text(
                              syncProvider.isSyncing
                                  ? 'Synchronizacja...'
                                  : 'Synchronizuj teraz',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'Odśwież listę kalendarzy',
                          icon: const Icon(Icons.refresh),
                          onPressed: () => syncProvider.refreshCalendars(),
                        ),
                      ],
                    ),
                  ] else ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: (!syncProvider.isConfigured ||
                                syncProvider.isSigningIn)
                            ? null
                            : () async {
                                final ok = await syncProvider.signIn();
                                if (ok && context.mounted) {
                                  await syncProvider.syncNow(jobProvider);
                                }
                              },
                        icon: syncProvider.isSigningIn
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.login_rounded),
                        label: const Text('Połącz konto Google'),
                      ),
                    ),
                  ],

                  if (syncProvider.lastError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      syncProvider.lastError!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ] else if (syncProvider.lastStatusMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      syncProvider.lastStatusMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text(
                      'Jak skonfigurować Google Cloud Console?',
                      style: TextStyle(fontSize: 13),
                    ),
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    children: const [
                      Text(
                        '1. Włącz "Google Calendar API" w Google Cloud Console.\n'
                        '2. Ustaw OAuth Consent Screen (zakres: .../auth/calendar) '
                        'i dodaj swój adres Gmail jako Test User.\n'
                        '3. Utwórz OAuth Client ID (Android): pakiet '
                        'com.freelancer.calendar.freelancer_calendar oraz SHA-1 '
                        'klucza podpisującego APK (release keystore).\n'
                        '4. Utwórz OAuth Client ID (Web application) i zapisz go '
                        'jako sekret GOOGLE_WEB_CLIENT_ID w repozytorium GitHub.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // === SEKCJA 2: DIAGNOSTYKA POWIADOMIEŃ (XIAOMI / ANDROID) ===
          _SectionHeader(
            icon: Icons.notifications_active_outlined,
            title: 'Powiadomienia i Xiaomi / HyperOS',
          ),
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Strefa czasowa: ${NotificationService.instance.localTimezoneName}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_checkingPermissions)
                    const LinearProgressIndicator()
                  else if (_permissionStatus != null) ...[
                    _PermissionRow(
                      label: 'Powiadomienia systemowe (POST_NOTIFICATIONS)',
                      granted: _permissionStatus!.notificationsGranted,
                    ),
                    const SizedBox(height: 6),
                    _PermissionRow(
                      label: 'Dokładne alarmy (SCHEDULE_EXACT_ALARM)',
                      granted: _permissionStatus!.exactAlarmsGranted,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await NotificationService.instance
                              .requestPermissions();
                          await _loadPermissionStatus();
                        },
                        icon: const Icon(Icons.security_rounded, size: 18),
                        label: const Text('Nadaj uprawnienia'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          await NotificationService.instance
                              .sendTestNotification();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Wysłano testowe powiadomienie.'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.notifications_outlined,
                          size: 18,
                        ),
                        label: const Text('Wyślij test'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Wskazówka dla telefonów Xiaomi (MIUI / HyperOS):\n'
                    'Ustawienia → Aplikacje → Kalendarz Freelancera → włącz Autostart '
                    'oraz ustaw Oszczędzanie baterii na "Bez ograniczeń".',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // === SEKCJA 3: KOPIA ZAPASOWA (JSON) ===
          _SectionHeader(
            icon: Icons.backup_outlined,
            title: 'Kopia zapasowa danych',
          ),
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Liczba zapisanych zleceń: ${jobProvider.jobs.length}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final jsonText =
                                await jobProvider.exportBackupJson();
                            await Clipboard.setData(
                              ClipboardData(text: jsonText),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Skopiowano kopię JSON do schowka — zapisz ją np. w notatkach.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          } catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Błąd eksportu: $e')),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.copy_all_rounded, size: 18),
                        label: const Text('Kopiuj backup JSON'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showImportDialog(context, jobProvider),
                        icon: const Icon(Icons.restore_rounded, size: 18),
                        label: const Text('Przywróć z JSON'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // === SEKCJA 4: WYGLĄD ===
          _SectionHeader(
            icon: Icons.palette_outlined,
            title: 'Motyw aplikacji',
          ),
          Card(
            elevation: 0.5,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined),
                    label: Text('System'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Jasny'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Ciemny'),
                  ),
                ],
                selected: {themeProvider.themeMode},
                onSelectionChanged: (modes) {
                  if (modes.isNotEmpty) {
                    themeProvider.setThemeMode(modes.first);
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  void _showImportDialog(BuildContext context, JobProvider jobProvider) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Przywróć kopię JSON'),
        content: SizedBox(
          width: double.maxFinite,
          child: TextField(
            controller: controller,
            maxLines: 8,
            decoration: const InputDecoration(
              hintText: 'Wklej tutaj zawartość kopii JSON...',
              border: OutlineInputBorder(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            onPressed: () async {
              final raw = controller.text.trim();
              if (raw.isEmpty) return;
              try {
                final count = await jobProvider.importBackupJson(raw);
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Zaimportowano zleceń: $count'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Błąd importu: $e'),
                      backgroundColor: Theme.of(context).colorScheme.error,
                    ),
                  );
                }
              }
            },
            child: const Text('Importuj'),
          ),
        ],
      ),
    ).then((_) => controller.dispose());
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final String label;
  final bool granted;

  const _PermissionRow({required this.label, required this.granted});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final color = granted
        ? (isDark ? Colors.green.shade300 : Colors.green.shade800)
        : theme.colorScheme.error;

    return Row(
      children: [
        Icon(
          granted ? Icons.check_circle_outline : Icons.error_outline,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(label, style: theme.textTheme.bodySmall),
        ),
        Text(
          granted ? 'OK' : 'Brak',
          style: TextStyle(color: color, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
