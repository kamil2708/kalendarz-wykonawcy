import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'providers/google_sync_provider.dart';
import 'providers/job_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/calendar_screen.dart';
import 'screens/job_detail_screen.dart';
import 'services/notification_service.dart';

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicjalizacja powiadomień (wraz ze strefą czasową urządzenia)
  final notificationService = NotificationService.instance;
  await notificationService.initialize();
  await notificationService.requestPermissions();

  final launchJobId = await notificationService.getLaunchJobId();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => JobProvider()),
        ChangeNotifierProvider(create: (_) => GoogleSyncProvider()),
      ],
      child: FreelancerCalendarApp(initialJobId: launchJobId),
    ),
  );
}

class FreelancerCalendarApp extends StatefulWidget {
  final String? initialJobId;

  const FreelancerCalendarApp({super.key, this.initialJobId});

  @override
  State<FreelancerCalendarApp> createState() => _FreelancerCalendarAppState();
}

class _FreelancerCalendarAppState extends State<FreelancerCalendarApp> {
  @override
  void initState() {
    super.initState();

    // Obsługa kliknięcia powiadomienia podczas działania aplikacji
    NotificationService.instance.setOnNotificationTap(_openJobDetail);

    // Obsługa uruchomienia aplikacji z powiadomienia (cold start)
    final initialJobId = widget.initialJobId;
    if (initialJobId != null && initialJobId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openJobDetail(initialJobId);
      });
    }
  }

  void _openJobDetail(String jobId) {
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return;
    navigator.push(
      MaterialPageRoute(
        builder: (context) => JobDetailScreen(jobId: jobId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeProvider>().themeMode;

    return MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: 'Kalendarz Wykonawcy',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A),
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A),
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
        ),
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('pl', 'PL'),
        Locale('en', 'US'),
      ],
      locale: const Locale('pl', 'PL'),
      home: const CalendarScreen(),
    );
  }
}
