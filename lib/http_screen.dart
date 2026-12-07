import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Именованный путь к этому экрану.
const String httpRoute = '/http';

/// Адрес учебного сервиса. httpbin.org умеет отдавать что угодно:
/// текст, картинки, json — и специально сделан для таких проверок.
const String _httpbin = 'https://httpbin.org';

/// Один слайд из ответа `httpbin.org/json`.
///
/// Это и есть «разбор json»: сервер присылает текст, а приложение
/// превращает его в обычные объекты Dart, с которыми уже удобно
/// работать — у них есть поля и их проверяет компилятор.
class Slide {
  Slide({required this.title, required this.type, required this.items});

  final String title;
  final String type;
  final List<String> items;

  /// Собрать слайд из одного элемента массива `slides`.
  ///
  /// Всё приводится к строке через интерполяцию и проверяется на null:
  /// чужому серверу нельзя верить на слово, поля может не оказаться.
  factory Slide.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return Slide(
      title: '${json['title'] ?? ''}',
      type: '${json['type'] ?? ''}',
      items: rawItems is List ? rawItems.map((e) => '$e').toList() : const [],
    );
  }
}

/// Весь ответ целиком: заголовок, автор, дата и список слайдов.
class SlideShow {
  SlideShow({
    required this.title,
    required this.author,
    required this.date,
    required this.slides,
  });

  final String title;
  final String author;
  final String date;
  final List<Slide> slides;

  factory SlideShow.fromJson(Map<String, dynamic> json) {
    final show = (json['slideshow'] ?? {}) as Map<String, dynamic>;
    final rawSlides = show['slides'];
    return SlideShow(
      title: '${show['title'] ?? ''}',
      author: '${show['author'] ?? ''}',
      date: '${show['date'] ?? ''}',
      slides: rawSlides is List
          ? rawSlides
              .whereType<Map<String, dynamic>>()
              .map(Slide.fromJson)
              .toList()
          : const [],
    );
  }
}

/// Запрос за json и его разбор.
///
/// `http.get` возвращает `Future`: ответ придёт не сразу, а когда
/// сервер ответит. `utf8.decode(response.bodyBytes)` вместо
/// `response.body` — чтобы русские буквы не превратились
/// в кракозябры: `body` по умолчанию читает ответ как latin-1.
Future<SlideShow> loadSlideShow() async {
  final response = await http.get(Uri.parse('$_httpbin/json'));
  if (response.statusCode != 200) {
    throw Exception('сервер ответил кодом ${response.statusCode}');
  }
  final data = jsonDecode(utf8.decode(response.bodyBytes));
  if (data is! Map<String, dynamic>) {
    throw Exception('в ответе не объект json');
  }
  return SlideShow.fromJson(data);
}

/// Запрос за картинкой. Приходят не буквы, а байты файла PNG —
/// их отдаёт `response.bodyBytes`, и показать их умеет `Image.memory`.
Future<Uint8List> loadPicture() async {
  final response = await http.get(Uri.parse('$_httpbin/image/png'));
  if (response.statusCode != 200) {
    throw Exception('сервер ответил кодом ${response.statusCode}');
  }
  return response.bodyBytes;
}

/// Экран задания: один запрос за картинкой, другой за json.
class HttpScreen extends StatefulWidget {
  const HttpScreen({super.key});

  @override
  State<HttpScreen> createState() => _HttpScreenState();
}

class _HttpScreenState extends State<HttpScreen> {
  late Future<Uint8List> _picture;
  late Future<SlideShow> _show;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Оба запроса уходят одновременно и ждут друг друга независимо:
  /// картинка появится, даже если json ещё не пришёл.
  void _load() {
    _picture = loadPicture();
    _show = loadSlideShow();
  }

  void _reload() => setState(_load);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('HTTP-запрос'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
            tooltip: 'Запросить заново',
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Приложение обращается к httpbin.org — учебному серверу, '
                'который отдаёт что попросишь. Здесь два запроса: '
                'за картинкой и за json.',
              ),
              const SizedBox(height: 20),
              const _Caption('1. Картинка: GET /image/png'),
              FutureBuilder<Uint8List>(
                future: _picture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const _Waiting('Качаем картинку...');
                  }
                  if (snapshot.hasError) {
                    return _Failed('${snapshot.error}');
                  }
                  final bytes = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.black12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Image.memory(bytes, height: 180),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Получено ${bytes.length} байт',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 28),
              const _Caption('2. JSON списком: GET /json'),
              FutureBuilder<SlideShow>(
                future: _show,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const _Waiting('Качаем json...');
                  }
                  if (snapshot.hasError) {
                    return _Failed('${snapshot.error}');
                  }
                  final show = snapshot.data!;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        show.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Автор: ${show.author} · дата: ${show.date}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final slide in show.slides)
                        Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.slideshow),
                            title: Text(slide.title),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('тип: ${slide.type}'),
                                for (final item in slide.items)
                                  Text('• $item'),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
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

/// Подпись над блоком.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
    );
  }
}

/// Общий вид ожидания.
class _Waiting extends StatelessWidget {
  const _Waiting(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(text),
        ],
      ),
    );
  }
}

/// Общий вид ошибки.
class _Failed extends StatelessWidget {
  const _Failed(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Не получилось: $text',
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }
}
