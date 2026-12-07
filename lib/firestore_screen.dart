import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'ui_kit.dart';

/// Именованный путь к этому экрану.
const String firestoreRoute = '/firestore';

/// Имя коллекции в Firestore. Коллекция — примерно то же, что таблица:
/// внутри лежат документы, у каждого свой набор полей.
const String _collection = 'posts';

/// Картинка хранится прямо в документе, строкой base64.
/// У документа Firestore жёсткий предел — 1 МБ на всё, поэтому
/// перед отправкой картинку уменьшаем и всё равно проверяем размер.
const int _maxImageBytes = 700 * 1024;

/// Экран задания: Firestore вместо Realtime Database.
///
/// Почему это другая база, хотя Firebase тот же: Realtime Database —
/// одно большое дерево json, а Firestore — коллекции документов,
/// у него свои запросы, свои правила доступа и свои индексы.
/// В проекте теперь работают обе, и видно разницу.
class FirestoreScreen extends StatefulWidget {
  const FirestoreScreen({super.key});

  @override
  State<FirestoreScreen> createState() => _FirestoreScreenState();
}

class _FirestoreScreenState extends State<FirestoreScreen> {
  final _text = TextEditingController();

  /// Выбранная, но ещё не отправленная картинка.
  Uint8List? _picked;

  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Выбор картинки с диска и уменьшение её до ширины 400 точек.
  ///
  /// Уменьшаем средствами самого Flutter (`instantiateImageCodec`
  /// с targetWidth) — отдельная библиотека для этого не нужна.
  /// Без уменьшения фотография с телефона весит несколько мегабайт
  /// и в документ Firestore просто не влезет.
  Future<void> _pickImage() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
      );
      if (file == null) return;

      final original = await file.readAsBytes();
      final codec = await ui.instantiateImageCodec(original, targetWidth: 400);
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      final small = data!.buffer.asUint8List();

      if (small.length > _maxImageBytes) {
        if (mounted) {
          showMessage(context, 'Картинка слишком большая даже после сжатия');
        }
        return;
      }
      setState(() => _picked = small);
    } catch (e) {
      if (mounted) showMessage(context, 'Не удалось открыть картинку: $e');
    }
  }

  /// Отправка записи в Firestore.
  Future<void> _send() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final text = _text.text.trim();
    if (text.isEmpty && _picked == null) {
      showMessage(context, 'Напишите текст или выберите картинку');
      return;
    }
    final author = emailToLogin(user.email);

    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection(_collection).add({
        'uid': user.uid,
        'author': author.isEmpty ? 'без имени' : author,
        'text': text,
        // Картинка — строка base64 или null, если её не выбирали.
        'image': _picked == null ? null : base64Encode(_picked!),
        // Время ставит сервер, а не телефон: часы на устройстве
        // могут врать, а порядок записей важен.
        'createdAt': FieldValue.serverTimestamp(),
      });
      _text.clear();
      setState(() => _picked = null);
      if (mounted) showMessage(context, 'Отправлено');
    } catch (e) {
      if (mounted) showMessage(context, 'Не удалось отправить: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(String id) async {
    try {
      await FirebaseFirestore.instance
          .collection(_collection)
          .doc(id)
          .delete();
      if (mounted) showMessage(context, 'Удалено');
    } catch (e) {
      if (mounted) showMessage(context, 'Не удалось удалить: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Firestore: свои записи'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      // Следим за входом: если человек войдёт на вкладке Firebase,
      // этот экран сам перестанет просить вход.
      body: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, authSnapshot) {
          final user = authSnapshot.data ?? FirebaseAuth.instance.currentUser;
          if (user == null) return const _NeedSignIn();
          return _body(user);
        },
      ),
    );
  }

  Widget _body(User user) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Это вторая база Firebase — Firestore. В ней не дерево, '
              'а коллекция документов. Можно отправить текст, картинку '
              'или и то и другое; удалять разрешено только свои записи.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _text,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Текст записи',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickImage,
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('Выбрать картинку'),
                ),
                const SizedBox(width: 12),
                if (_picked != null) ...[
                  Image.memory(_picked!, height: 48),
                  IconButton(
                    tooltip: 'Убрать картинку',
                    onPressed: () => setState(() => _picked = null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _busy ? null : _send,
              icon: const Icon(Icons.send),
              label: Text(_busy ? 'Отправляем...' : 'Отправить в Firestore'),
            ),
            const SizedBox(height: 20),
            const Divider(),
            const Text(
              'Записи из базы',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),

            // snapshots() — это поток: список обновляется сам,
            // без кнопки «обновить», как только кто-то что-то добавил.
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection(_collection)
                  .orderBy('createdAt', descending: true)
                  .limit(30)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _FirestoreError('${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Пока пусто')),
                  );
                }
                return Column(
                  children: [
                    for (final doc in docs)
                      _PostCard(
                        data: doc.data(),
                        mine: doc.data()['uid'] == user.uid,
                        onDelete: () => _delete(doc.id),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Назад'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Одна запись из коллекции.
class _PostCard extends StatelessWidget {
  const _PostCard({
    required this.data,
    required this.mine,
    required this.onDelete,
  });

  final Map<String, dynamic> data;
  final bool mine;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final image = data['image'];
    final stamp = data['createdAt'];
    final when = stamp is Timestamp ? stamp.toDate() : null;
    String two(int n) => n.toString().padLeft(2, '0');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline, size: 16),
                const SizedBox(width: 6),
                Text(
                  '${data['author'] ?? 'без имени'}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 8),
                if (when != null)
                  Text(
                    '${two(when.day)}.${two(when.month)} '
                    '${two(when.hour)}:${two(when.minute)}',
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                const Spacer(),
                if (mine)
                  IconButton(
                    tooltip: 'Удалить свою запись',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                  ),
              ],
            ),
            if ('${data['text'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('${data['text']}'),
            ],
            if (image is String && image.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.memory(base64Decode(image), height: 160),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Если человек ещё не вошёл во вкладке Firebase.
class _NeedSignIn extends StatelessWidget {
  const _NeedSignIn();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: Colors.grey),
            const SizedBox(height: 16),
            const Text(
              'Сначала войдите на вкладке Firebase.\n'
              'Firestore настроен так, что писать и читать может '
              'только вошедший человек — как и положено базе с данными.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back),
              label: const Text('Назад'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Понятное объяснение самой частой ошибки: база ещё не создана.
class _FirestoreError extends StatelessWidget {
  const _FirestoreError(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final notCreated = text.contains('NOT_FOUND') ||
        text.contains('does not exist') ||
        text.contains('not-found');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Firestore вернул ошибку: $text',
            style: const TextStyle(color: Colors.red),
          ),
          if (notCreated) ...[
            const SizedBox(height: 10),
            const Text(
              'Похоже, база Firestore ещё не создана в консоли Firebase. '
              'Как её создать и выложить правила — написано в разделе '
              '«Firestore» в INSTRUCTIONS.md.',
            ),
          ],
        ],
      ),
    );
  }
}
