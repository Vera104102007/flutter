import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;

/// Именованный путь к этому экрану.
const String rxRoute = '/rx';

/// Как часто ходим на сервер.
const Duration pollPeriod = Duration(seconds: 20);

/// Контроллер на GetX.
///
/// Главная идея Rx: значение объявляется «наблюдаемым» — с `.obs`.
/// Виджет, завёрнутый в `Obx`, сам подписывается на те наблюдаемые,
/// которые он прочитал, и перерисовывается, когда они меняются.
/// Никакого `setState` здесь нет вообще: контроллер про экран
/// ничего не знает, он просто меняет свои поля.
class HttpPollController extends GetxController {
  /// Последний полученный от сервера идентификатор.
  final uuid = ''.obs;

  /// Во сколько пришёл последний ответ.
  final updatedAt = ''.obs;

  /// Сколько запросов уже сделано — видно, что опрос идёт.
  final requests = 0.obs;

  /// Сколько секунд осталось до следующего запроса.
  /// Меняется каждую секунду — по нему хорошо видно, что Obx живой.
  final secondsLeft = pollPeriod.inSeconds.obs;

  /// Идёт ли запрос прямо сейчас.
  final loading = false.obs;

  /// Текст последней ошибки, пустая строка — ошибки нет.
  final error = ''.obs;

  Timer? _ticker;

  /// onInit у GetxController — это аналог initState у виджета:
  /// вызывается один раз, когда контроллер создан.
  @override
  void onInit() {
    super.onInit();
    fetch();
    // Тикаем раз в секунду: так виден обратный отсчёт, а когда он
    // дошёл до нуля — уходит очередной запрос. Это ровно «раз
    // в 20 секунд», просто с видимым таймером.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (secondsLeft.value <= 1) {
        fetch();
      } else {
        secondsLeft.value--;
      }
    });
  }

  /// onClose — аналог dispose. Таймер обязательно гасим, иначе он
  /// продолжит стучать на сервер после закрытия экрана.
  @override
  void onClose() {
    _ticker?.cancel();
    super.onClose();
  }

  /// Один запрос к httpbin. Каждый вызов возвращает новый uuid —
  /// поэтому сразу видно, что данные действительно обновились.
  Future<void> fetch() async {
    secondsLeft.value = pollPeriod.inSeconds;
    loading.value = true;
    error.value = '';
    try {
      final response =
          await http.get(Uri.parse('https://httpbin.org/uuid'));
      if (response.statusCode != 200) {
        throw Exception('сервер ответил кодом ${response.statusCode}');
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      // Простое присваивание в .value — и все Obx, которые читают
      // это поле, перерисуются сами.
      uuid.value = '${data['uuid'] ?? ''}';
      updatedAt.value = _now();
      requests.value++;
    } catch (e) {
      error.value = '$e';
    } finally {
      loading.value = false;
    }
  }

  String _now() {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }
}

/// Экран задания: контроллер живёт, пока открыт экран.
class RxScreen extends StatefulWidget {
  const RxScreen({super.key});

  @override
  State<RxScreen> createState() => _RxScreenState();
}

class _RxScreenState extends State<RxScreen> {
  late final HttpPollController c;

  @override
  void initState() {
    super.initState();
    // Get.put кладёт контроллер в общий ящик GetX: дальше его можно
    // достать из любого места через Get.find — передавать его
    // руками через конструкторы не нужно.
    c = Get.put(HttpPollController());
  }

  @override
  void dispose() {
    // Убираем контроллер вместе с экраном: сработает onClose,
    // таймер остановится и запросы прекратятся. Фоновый трафик,
    // когда экран закрыт, нам не нужен.
    Get.delete<HttpPollController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Обновление раз в 20 секунд'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Контроллер GetX сам ходит на httpbin.org раз в 20 секунд. '
                'Ни одной строчки setState на этом экране нет: значения '
                'помечены как .obs, а виджеты обёрнуты в Obx и '
                'перерисовываются сами.',
              ),
              const SizedBox(height: 20),

              // Обратный отсчёт. Obx читает secondsLeft — значит,
              // перерисуется каждую секунду.
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Obx(
                    () => Column(
                      children: [
                        Text(
                          'Следующий запрос через ${c.secondsLeft} с',
                          style: const TextStyle(fontSize: 16),
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: c.secondsLeft.value / pollPeriod.inSeconds,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Данные последнего ответа. Этот Obx читает другие поля
              // и перерисовывается только когда меняются они.
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Obx(
                    () => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Ответ сервера',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            const Spacer(),
                            if (c.loading.value)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (c.error.isNotEmpty)
                          Text(
                            'Ошибка: ${c.error}',
                            style: const TextStyle(color: Colors.red),
                          )
                        else
                          SelectableText(
                            c.uuid.value.isEmpty ? '—' : c.uuid.value,
                            style: const TextStyle(fontSize: 13),
                          ),
                        const SizedBox(height: 10),
                        Text(
                          'Обновлено: ${c.updatedAt.value.isEmpty ? "—" : c.updatedAt}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          'Запросов сделано: ${c.requests}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: c.fetch,
                icon: const Icon(Icons.bolt),
                label: const Text('Запросить сейчас, не дожидаясь'),
              ),
              const SizedBox(height: 8),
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
