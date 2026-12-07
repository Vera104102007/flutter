import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'push_config.dart';
import 'ui_kit.dart';

/// Именованный путь к этому экрану.
const String pushRoute = '/push';

/// Экран пуш-уведомлений.
///
/// Задание было «понять, какие данные необходимы». Половина из них
/// создаётся руками в консолях — поэтому экран не только подключает
/// уведомления, но и честно показывает, чего ещё не хватает.
class PushScreen extends StatefulWidget {
  const PushScreen({super.key});

  @override
  State<PushScreen> createState() => _PushScreenState();
}

class _PushScreenState extends State<PushScreen> {
  /// Разрешение от человека: спрошено ли и что ответили.
  AuthorizationStatus? _status;

  /// Идентификатор этой установки приложения (FID).
  /// Именно на него адресуется уведомление.
  String? _id;

  String _error = '';
  bool _busy = false;

  /// Сообщения, пришедшие, пока экран открыт.
  final List<RemoteMessage> _received = [];

  StreamSubscription<String>? _registeredSub;
  StreamSubscription<RemoteMessage>? _messageSub;

  bool get _firebaseReady => Firebase.apps.isNotEmpty;

  /// На вебе без ключа VAPID ничего не получится.
  bool get _keyMissing => kIsWeb && vapidPublicKey.isEmpty;

  @override
  void initState() {
    super.initState();
    if (!_firebaseReady) return;

    // Регистрация завершается не сразу: результат приходит потоком.
    _registeredSub = FirebaseMessaging.instance.onRegistered.listen(
      (id) {
        if (mounted) setState(() => _id = id);
      },
      onError: (e) {
        if (mounted) setState(() => _error = '$e');
      },
    );

    // Сообщения, которые приходят, пока приложение открыто.
    // Их система сама не показывает — показывать должны мы.
    _messageSub = FirebaseMessaging.onMessage.listen((message) {
      if (!mounted) return;
      setState(() => _received.insert(0, message));
      showMessage(
        context,
        'Пуш: ${message.notification?.title ?? 'без заголовка'}',
      );
    });

    _refreshStatus();
  }

  @override
  void dispose() {
    _registeredSub?.cancel();
    _messageSub?.cancel();
    super.dispose();
  }

  Future<void> _refreshStatus() async {
    try {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      if (mounted) setState(() => _status = settings.authorizationStatus);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// Спросить разрешение и, если дали, зарегистрироваться в FCM.
  Future<void> _enable() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      // Браузер (и iOS) показывают системный вопрос. Ответ «нет»
      // запоминается, и второй раз спросить уже нельзя — только
      // через настройки сайта.
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (mounted) setState(() => _status = settings.authorizationStatus);

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        return;
      }

      // На вебе нужен публичный ключ VAPID и наш service worker.
      // Путь к нему относительный: на Pages приложение лежит
      // в папке /flutter/, и абсолютный путь туда не попал бы.
      await FirebaseMessaging.instance.register(
        vapidKey: kIsWeb && vapidPublicKey.isNotEmpty ? vapidPublicKey : null,
        serviceWorkerScriptPath: kIsWeb ? 'firebase-messaging-sw.js' : null,
      );
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get _statusText {
    switch (_status) {
      case AuthorizationStatus.authorized:
        return 'разрешено';
      case AuthorizationStatus.denied:
        return 'запрещено';
      case AuthorizationStatus.deniedPermanently:
        return 'запрещено насовсем — только через настройки сайта';
      case AuthorizationStatus.provisional:
        return 'разрешено по-тихому';
      case AuthorizationStatus.notDetermined:
        return 'ещё не спрашивали';
      case null:
        return 'неизвестно';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Пуш-уведомления'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!_firebaseReady)
                const _Box(
                  color: Colors.red,
                  icon: Icons.error_outline,
                  child: Text('Firebase не запустился, уведомления недоступны.'),
                )
              else ...[
                Text('Разрешение: $_statusText'),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _enable,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(
                    _busy ? 'Спрашиваем...' : 'Включить уведомления',
                  ),
                ),
                const SizedBox(height: 16),
                if (_keyMissing)
                  const _Box(
                    color: Colors.orange,
                    icon: Icons.vpn_key_outlined,
                    child: Text(
                      'Ключ Web Push (VAPID) ещё не вписан, поэтому адрес '
                      'для уведомлений браузер не выдаст.\n\n'
                      'Консоль Firebase → Project settings → Cloud '
                      'Messaging → Web Push certificates → Generate key '
                      'pair. Длинную строку из «Key pair» вставить '
                      'в lib/push_config.dart.',
                    ),
                  ),
                if (_error.isNotEmpty)
                  _Box(
                    color: Colors.red,
                    icon: Icons.error_outline,
                    child: Text(_error),
                  ),
                if (_id != null) ...[
                  const Text(
                    'Адрес этой установки приложения',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Уведомление шлётся не «человеку», а вот на этот '
                    'идентификатор. При переустановке он меняется, '
                    'поэтому в настоящем приложении его сохраняют в базу.',
                    style: TextStyle(fontSize: 13, color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    _id!,
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
                const SizedBox(height: 20),
                const Divider(),
                const Text(
                  'Пришедшие сообщения',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Здесь появляются уведомления, которые пришли, пока '
                  'приложение открыто: такие система сама не показывает, '
                  'их показывает само приложение. Если вкладка закрыта, '
                  'уведомление покажет service worker.',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                if (_received.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: Text('Пока ничего не приходило')),
                  )
                else
                  for (final message in _received)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.notifications),
                        title: Text(
                          message.notification?.title ?? 'без заголовка',
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(message.notification?.body ?? ''),
                            if (message.data.isNotEmpty)
                              Text(
                                'data: ${message.data}',
                                style: const TextStyle(fontSize: 12),
                              ),
                          ],
                        ),
                      ),
                    ),
              ],
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Назад'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Цветная плашка с пояснением.
class _Box extends StatelessWidget {
  const _Box({
    required this.color,
    required this.icon,
    required this.child,
  });

  final Color color;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(child: child),
        ],
      ),
    );
  }
}
