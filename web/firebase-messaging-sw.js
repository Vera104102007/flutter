// Service worker для пуш-уведомлений.
//
// Это отдельная маленькая программа, которая живёт в браузере рядом
// с сайтом и работает, даже когда вкладка закрыта. Именно она ловит
// уведомление и показывает его. Без этого файла веб-пуши невозможны
// в принципе: браузер просто некому будет разбудить.
//
// Файл обязан лежать в корне сайта (в папке web проекта) и называться
// именно так — этого имени ждёт Firebase.

importScripts('https://www.gstatic.com/firebasejs/13.1.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/13.1.0/firebase-messaging-compat.js');

// Те же настройки, что в lib/firebase_options.dart.
// Секретного тут ничего нет: это публичные идентификаторы проекта,
// они и так уходят в браузер вместе с приложением.
firebase.initializeApp({
  apiKey: 'AIzaSyDzKkESGzGrZU_-177dgJs3vPQATmn1p3g',
  appId: '1:536514315583:web:8274f9fbcdc01126923f8a',
  messagingSenderId: '536514315583',
  projectId: 'flutter-app-982b4',
  authDomain: 'flutter-app-982b4.firebaseapp.com',
  storageBucket: 'flutter-app-982b4.firebasestorage.app',
});

const messaging = firebase.messaging();

// Срабатывает, когда уведомление пришло, а вкладка закрыта или
// свёрнута. Если вкладка открыта, сообщение ловит само приложение
// (FirebaseMessaging.onMessage), и сюда оно не попадает.
messaging.onBackgroundMessage(function (payload) {
  const notification = payload.notification || {};
  const title = notification.title || 'Уведомление';
  self.registration.showNotification(title, {
    body: notification.body || '',
    icon: 'icons/Icon-192.png',
  });
});
