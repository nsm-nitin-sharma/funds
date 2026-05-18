import 'package:Funds/pages/HomePage.dart';
import 'package:Funds/pages/PinEntryPage.dart';
import 'package:Funds/pages/login_user.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';



Future<void> _askNotificationPermission() async {
  // Android 13+ requires runtime permission for notifications
  if (await Permission.notification.isDenied ||
      await Permission.notification.isPermanentlyDenied) {
    await Permission.notification.request();
  }

  // iOS automatically asks when initializing Darwin settings (handled)
}
//---------------------------------

//----------background massaging handling
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("🔔 Background message: ${message.messageId}");
}

//---------------------------

//-----------------theme state----------------------------
final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);
//------------------------------------

//----------------main--------------------------------
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  //-------------initialize supabase----------------------
  await Supabase.initialize(
    url: 'https://pfvnszopydmkexdkklna.supabase.co',
    anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InBmdm5zem9weWRta2V4ZGtrbG5hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTE3Nzc4NjAsImV4cCI6MjA2NzM1Mzg2MH0.KGULS1J7gwuxLSgu9b87cqY0N_F1qPMo5cxIJ-5jQFA',
  );
//-----------------------------------------------



  //-------------initialize firebase
  await Firebase.initializeApp();

  //Ask Notification Permission (for Android13+)
  await FirebaseMessaging.instance.requestPermission();
  //handle background massaging
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  //---------------------------------


  // -----------------🔑  Load saved theme preference BEFORE running MyApp
  final prefs   = await SharedPreferences.getInstance();
  final isDark  = prefs.getBool('darkMode') ?? false;
  themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;
//---------------

  //-------------------------notification access----------------------
  final firstLaunch = prefs.getBool('firstLaunch') ?? true;
  if (firstLaunch) {
    await _askNotificationPermission();
    await prefs.setBool('firstLaunch', false);
  }
//----------------------------------------

  //------------
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (_, mode, __) {
        final session = Supabase.instance.client.auth.currentSession;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'Funds',
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: mode,
          routes: {
            '/home': (_)  => const HomePage(),
            '/login': (_) => const LoginPage(),
            '/pin':   (_) => const PinEntryPage(),
          },
          // 👇 session decides the first screen
          home: session != null ? const PinEntryPage()
              : const LoginPage(),
        );
      },
    );
  }
}
