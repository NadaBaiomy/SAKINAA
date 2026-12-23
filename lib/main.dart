import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:webview_flutter/webview_flutter.dart';

final notes = FlutterLocalNotificationsPlugin();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  final zone = await FlutterTimezone.getLocalTimezone();
  tz.setLocalLocation(tz.getLocation(zone.identifier));
  await notes.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  runApp(const MaterialApp(debugShowCheckedModeBanner: false, home: Home()));
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final WebViewController web = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..addJavaScriptChannel('Native', onMessageReceived: (m) => remind(m.message))
    ..loadFlutterAsset('assets/sakina.html');

  Future<void> remind(String message) async {
    final data = jsonDecode(message) as Map<String, dynamic>;
    final ar = data['ar'] as bool;
    final android = notes.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ios = notes.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    final allowed = await android?.requestNotificationsPermission() ??
        await ios?.requestPermissions(alert: true, sound: true) ??
        false;
    if (allowed) {
      await schedule(1, data['am'], ar ? 'أذكار الصباح ☀️' : 'Morning adhkar ☀️');
      await schedule(2, data['pm'], ar ? 'أذكار المساء 🌙' : 'Evening adhkar 🌙');
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(allowed
          ? (ar ? 'تم تفعيل التذكير' : 'Reminders are on')
          : (ar ? 'اسمحي بالإشعارات من إعدادات الجهاز' : 'Allow notifications in settings')),
    ));
  }

  Future<void> schedule(int id, String time, String title) async {
    if (time.isEmpty) return notes.cancel(id: id);
    final parts = time.split(':').map(int.parse).toList();
    final now = tz.TZDateTime.now(tz.local);
    var at = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, parts[0], parts[1]);
    if (at.isBefore(now)) at = at.add(const Duration(days: 1));
    await notes.zonedSchedule(
      id: id,
      title: title,
      scheduledDate: at,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('adhkar', 'Adhkar reminders'),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF7F3E8),
        body: SafeArea(child: WebViewWidget(controller: web)),
      );
}
