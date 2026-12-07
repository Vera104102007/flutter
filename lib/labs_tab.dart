import 'package:flutter/material.dart';

import 'check_screen.dart';
import 'firestore_screen.dart';
import 'http_screen.dart';
import 'push_screen.dart';
import 'rx_screen.dart';

/// Третья вкладка: список учебных заданий.
///
/// Вкладки Supabase и Firebase она не трогает — это отдельная
/// страница со ссылками. Каждая ссылка открывает свой экран
/// по именованному пути, через Navigator.pushNamed.
class LabsTab extends StatelessWidget {
  const LabsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            Text(
              'Отдельные задания. Каждое открывается на своём экране '
              'по именованному пути — вкладки с пользователями они '
              'не затрагивают.',
            ),
            SizedBox(height: 16),
            _LabCard(
              icon: Icons.network_check,
              title: 'Проверка связи',
              subtitle: 'Future<String>, ожидание 3 секунды, FutureBuilder',
              route: checkRoute,
            ),
            _LabCard(
              icon: Icons.cloud_download_outlined,
              title: 'HTTP-запрос',
              subtitle: 'httpbin.org: картинка и разобранный json списком',
              route: httpRoute,
            ),
            _LabCard(
              icon: Icons.autorenew,
              title: 'Обновление раз в 20 секунд',
              subtitle: 'Контроллер GetX, значения .obs и виджеты Obx',
              route: rxRoute,
            ),
            _LabCard(
              icon: Icons.note_add_outlined,
              title: 'Firestore',
              subtitle: 'Вторая база Firebase: свои записи, текст и картинки',
              route: firestoreRoute,
            ),
            _LabCard(
              icon: Icons.notifications_active_outlined,
              title: 'Пуш-уведомления',
              subtitle: 'Разрешение, адрес установки и приём сообщений',
              route: pushRoute,
            ),
          ],
        ),
      ),
    );
  }
}

/// Одна карточка со ссылкой на экран задания.
class _LabCard extends StatelessWidget {
  const _LabCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: Colors.blue),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.pushNamed(context, route),
      ),
    );
  }
}
