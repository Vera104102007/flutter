import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'check_screen.dart';
import 'firebase_options.dart';
import 'firebase_tab.dart';
import 'firestore_screen.dart';
import 'http_screen.dart';
import 'labs_tab.dart';
import 'push_screen.dart';
import 'rx_screen.dart';
import 'supabase_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Подключение к Supabase.
  await Supabase.initialize(
    url: 'https://cgqhvdqaveelzszcfgtj.supabase.co',
    publishableKey: 'sb_publishable_vTBGqP1LexerCIaWXZq2ng_3TolOPT6',
  );

  // Подключение к Firebase. Если оно не удалось, приложение всё равно
  // запустится, а вкладка Firebase покажет подсказку.
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase не запустился: $e');
  }

  runApp(MyApp(firebaseReady: firebaseReady));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.firebaseReady});

  final bool firebaseReady;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
        // Шрифт берётся из файлов приложения (см. pubspec), а не из
        // интернета. Иначе там, где закрыт fonts.gstatic.com, текст
        // не рисуется совсем: поля и кнопки остаются пустыми.
        fontFamily: 'Roboto',
      ),
      home: HomeShell(firebaseReady: firebaseReady),
      // Именованные пути: по строке-имени Navigator находит, какой
      // экран построить. Удобно тем, что экран можно открыть из любого
      // места приложения, не создавая его класс руками.
      routes: {
        checkRoute: (context) => const CheckScreen(),
        httpRoute: (context) => const HttpScreen(),
        rxRoute: (context) => const RxScreen(),
        firestoreRoute: (context) => const FirestoreScreen(),
        pushRoute: (context) => const PushScreen(),
      },
    );
  }
}

/// Каркас приложения: заголовок и нижнее меню из трёх вкладок.
/// Вкладки Supabase и Firebase независимы: у каждой своя авторизация
/// и своя база данных. Третья вкладка — список учебных заданий.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.firebaseReady});

  final bool firebaseReady;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  /// Заголовок для каждой вкладки: по порядку, как в нижнем меню.
  static const _titles = [
    'Пользователи Supabase',
    'Пользователи Firebase',
    'Задания',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Icon(Icons.people),
        title: Text(_titles[_index]),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          // Переход на второй экран по именованному пути.
          IconButton(
            onPressed: () => Navigator.pushNamed(context, checkRoute),
            icon: const Icon(Icons.network_check),
            tooltip: 'Проверка связи',
          ),
        ],
      ),
      // IndexedStack держит все вкладки живыми:
      // вход не сбрасывается при переключении между ними.
      body: IndexedStack(
        index: _index,
        children: [
          const SupabaseTab(),
          FirebaseTab(ready: widget.firebaseReady),
          const LabsTab(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.storage), label: 'Supabase'),
          NavigationDestination(
            icon: Icon(Icons.local_fire_department),
            label: 'Firebase',
          ),
          NavigationDestination(icon: Icon(Icons.school), label: 'Задания'),
        ],
      ),
    );
  }
}
