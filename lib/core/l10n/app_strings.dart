import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:biletflow/features/account/l10n/account_strings.dart';
import 'package:biletflow/features/admin/l10n/admin_strings.dart';
import 'package:biletflow/features/attendee/l10n/attendee_strings.dart';
import 'package:biletflow/features/organizer/l10n/organizer_strings.dart';
import 'package:biletflow/features/organizer_ops/l10n/organizer_ops_strings.dart';

final localeProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);

class LocaleController extends Notifier<Locale> {
  @override
  Locale build() => const Locale('en');
  void set(String code) => state = Locale(code);
}

extension AppStrings on BuildContext {
  String tr(String key) {
    final code = Localizations.localeOf(this).languageCode;
    final index = code == 'ru'
        ? 0
        : code == 'kk'
        ? 1
        : -1;
    return index < 0 ? key : _allStrings[key]?[index] ?? key;
  }
}

final _allStrings = <String, List<String>>{
  ..._strings,
  ...attendeeStrings,
  ...organizerStrings,
  ...organizerOpsStrings,
  ...adminStrings,
  ...accountStrings,
};

const _strings = <String, List<String>>{
  'Check-in is not open for this event.': [
    'Для этого события вход сейчас закрыт.',
    'Бұл іс-шара үшін кіру қазір жабық.',
  ],
  'Full QR text (starts with T1.)': [
    'Полный текст QR (начинается с T1.)',
    'QR толық мәтіні (T1.-ден басталады)',
  ],
  'Check-in recorded': ['Вход отмечен', 'Кіру белгіленді'],
  'Discover': ['Афиша', 'Іс-шаралар'],
  'Organize': ['Организатор', 'Ұйымдастырушы'],
  'Admin': ['Админ', 'Әкімші'],
  'My tickets': ['Мои билеты', 'Менің билеттерім'],
  'Check people in by scanning their ticket QR code.': [
    'Отмечайте гостей, сканируя QR-код билета.',
    'Қонақтарды билеттің QR кодын сканерлеп белгілеңіз.',
  ],
  'Sign in to your BiletFlow account': [
    'Войдите в аккаунт BiletFlow',
    'BiletFlow тіркелгіңізге кіріңіз',
  ],
  'The server took too long to respond. Check your connection.': [
    'Сервер долго не отвечает. Проверьте соединение.',
    'Сервер ұзақ жауап бермеді. Байланысты тексеріңіз.',
  ],
  'Could not reach BiletFlow. Check your connection.': [
    'Не удалось связаться с BiletFlow. Проверьте соединение.',
    'BiletFlow-мен байланыс орнамады. Байланысты тексеріңіз.',
  ],
  'Not found.': ['Не найдено.', 'Табылмады.'],
  'You do not have access to this.': [
    'У вас нет доступа.',
    'Сізде қол жеткізу рұқсаты жоқ.',
  ],
  'Something went wrong.': ['Что-то пошло не так.', 'Бірдеңе дұрыс болмады.'],
  'BiletFlow is having trouble. Try again shortly.': [
    'У BiletFlow временные неполадки. Повторите позже.',
    'BiletFlow-да уақытша ақау бар. Кейінірек қайталаңыз.',
  ],
  'Your session expired. Please sign in again.': [
    'Сессия истекла. Войдите снова.',
    'Сеанс аяқталды. Қайта кіріңіз.',
  ],
  'Page not found': ['Страница не найдена', 'Бет табылмады'],
  'Back to home': ['На главную', 'Басты бетке'],
  'No internet connection. The check-in may still have been recorded: check the attendee list before scanning again.':
      [
        'Нет соединения. Вход мог быть записан: проверьте список гостей, прежде чем сканировать снова.',
        'Байланыс жоқ. Кіру жазылып кетуі мүмкін: қайта сканерлемес бұрын қонақтар тізімін тексеріңіз.',
      ],
  'This looks like the short ticket code. Check-in needs the full QR text, which starts with T1.':
      [
        'Это короткий код билета. Для входа нужен полный текст QR, он начинается с T1.',
        'Бұл билеттің қысқа коды. Кіру үшін T1-ден басталатын толық QR мәтіні қажет.',
      ],
  'Unable to clear the session. Please try again.': [
    'Не удалось выйти из аккаунта. Повторите попытку.',
    'Тіркелгіден шығу мүмкін емес. Қайта көріңіз.',
  ],
  'Ticket code is required.': ['Введите код билета.', 'Билет кодын енгізіңіз.'],
  'Signed in as': ['Выполнен вход:', 'Кірген пайдаланушы:'],
  'Attendance excludes cancelled and refunded tickets.': [
    'Посещаемость не учитывает отменённые и возвращённые билеты.',
    'Қатысу есебіне күші жойылған және қайтарылған билеттер кірмейді.',
  ],
  'BF-1001 / BF-1002: valid • BF-1003: used • BF-1004: cancelled • BF-1005: refunded • TCK-OTHER: wrong event • PROMO-DEMO: campaign':
      [
        'BF-1001 / BF-1002: действительны • BF-1003: использован • BF-1004: отменён • BF-1005: возвращён • TCK-OTHER: другое событие • PROMO-DEMO: промокод',
        'BF-1001 / BF-1002: жарамды • BF-1003: қолданылған • BF-1004: күші жойылған • BF-1005: қайтарылған • TCK-OTHER: басқа іс-шара • PROMO-DEMO: науқан',
      ],
  'If camera access is denied, enable it in system settings.': [
    'Если доступ к камере запрещён, разрешите его в настройках устройства.',
    'Камераға кіруге тыйым салынса, құрылғы параметрлерінен рұқсат беріңіз.',
  ],
  'Connection unavailable. No check-in was recorded. Retry when connected.': [
    'Нет соединения. Вход не отмечен. Повторите при подключении.',
    'Байланыс жоқ. Кіру белгіленбеді. Байланыс орнағанда қайталаңыз.',
  ],
  'Connection unavailable. No changes were recorded.': [
    'Нет соединения. Изменения не сохранены.',
    'Байланыс жоқ. Өзгерістер сақталмады.',
  ],
  'Unable to restore the session. Please sign in again.': [
    'Не удалось восстановить сессию. Войдите снова.',
    'Сеансты қалпына келтіру мүмкін емес. Қайта кіріңіз.',
  ],
  'Unable to save the session. Please try again.': [
    'Не удалось сохранить сессию. Повторите попытку.',
    'Сеансты сақтау мүмкін емес. Қайта көріңіз.',
  ],
  'Event is unavailable for check-in.': [
    'Событие недоступно для отметки.',
    'Іс-шараға кіруді белгілеу мүмкін емес.',
  ],
  'Sign in': ['Войти', 'Кіру'],
  'Welcome back.': ['С возвращением.', 'Қайта қош келдіңіз.'],
  'Every entry, effortless.': [
    'Лёгкий вход на событие.',
    'Іс-шараға оңай кіру.',
  ],
  'Event staff access': ['Доступ для сотрудников', 'Қызметкерлерге кіру'],
  'Email': ['Эл. почта', 'Электрондық пошта'],
  'Password': ['Пароль', 'Құпиясөз'],
  'Enter a valid email address.': [
    'Введите корректную почту.',
    'Дұрыс пошта мекенжайын енгізіңіз.',
  ],
  'Password must be at least 4 characters.': [
    'Минимум 4 символа.',
    'Кемінде 4 таңба қажет.',
  ],
  'Show password': ['Показать пароль', 'Құпиясөзді көрсету'],
  'Hide password': ['Скрыть пароль', 'Құпиясөзді жасыру'],
  'Signing in…': ['Вход…', 'Кіру…'],
  'Forgot password?': ['Забыли пароль?', 'Құпиясөзді ұмыттыңыз ба?'],
  'Password recovery': ['Восстановление пароля', 'Құпиясөзді қалпына келтіру'],
  'Recovery requires the backend. No email has been sent.': [
    'Для восстановления нужен сервер. Письмо не отправлено.',
    'Қалпына келтіру үшін сервер қажет. Хат жіберілген жоқ.',
  ],
  'Continue': ['Продолжить', 'Жалғастыру'],
  'Demo mode': ['Демо-режим', 'Демо режимі'],
  'Local simulation • no real admissions': [
    'Локальная симуляция • без реального допуска',
    'Жергілікті симуляция • нақты кіруге рұқсат бермейді',
  ],
  'Use any valid email and a password of 4+ characters. Demo check-ins reset when the app restarts.':
      [
        'Любая корректная почта и пароль от 4 символов. Демо-отметки сбрасываются при перезапуске.',
        'Дұрыс пошта мен 4+ таңбалы құпиясөзді қолданыңыз. Демо белгілер қолданба қайта қосылғанда өшеді.',
      ],
  'Select event': ['Выберите событие', 'Іс-шараны таңдаңыз'],
  'Your events': ['Ваши события', 'Сіздің іс-шараларыңыз'],
  'Only events assigned to you appear here.': [
    'Здесь только назначенные вам события.',
    'Мұнда тек сізге тағайындалған іс-шаралар бар.',
  ],
  'Search events': ['Поиск событий', 'Іс-шараларды іздеу'],
  'All': ['Все', 'Барлығы'],
  'Active': ['Активные', 'Белсенді'],
  'Upcoming': ['Предстоящие', 'Алдағы'],
  'Completed': ['Завершённые', 'Аяқталған'],
  'Cancelled': ['Отменён', 'Күші жойылған'],
  'No events assigned to you.': [
    'Нет назначенных событий.',
    'Тағайындалған іс-шаралар жоқ.',
  ],
  'No matching events': ['События не найдены', 'Іс-шаралар табылмады'],
  'Reload': ['Обновить', 'Жаңарту'],
  'Sign out': ['Выйти', 'Шығу'],
  'Account': ['Аккаунт', 'Тіркелгі'],
  'Event admin': ['Администратор события', 'Іс-шара әкімшісі'],
  'Language': ['Язык', 'Тіл'],
  'Overview': ['Обзор', 'Шолу'],
  'Scan': ['Сканер', 'Сканер'],
  'Attendees': ['Участники', 'Қатысушылар'],
  'Activity': ['История', 'Тарих'],
  'Registered': ['Зарегистрировано', 'Тіркелген'],
  'Checked in': ['Отмечено', 'Кіргендер'],
  'Remaining': ['Ожидаются', 'Күтілуде'],
  'Attendance': ['Посещаемость', 'Қатысу'],
  'Start scanning': ['Начать сканирование', 'Сканерлеуді бастау'],
  'Find attendee': ['Найти участника', 'Қатысушыны табу'],
  'Event details': ['О событии', 'Іс-шара туралы'],
  'Check-in permissions': ['Права на вход', 'Кіру құқықтары'],
  'Scan, check in and undo': [
    'Сканирование, отметка и отмена',
    'Сканерлеу, белгілеу және қайтару',
  ],
  'Scan and check in only': [
    'Сканирование и отметка',
    'Тек сканерлеу және белгілеу',
  ],
  'Read only': ['Только просмотр', 'Тек көру'],
  'Check-in unavailable for this event.': [
    'Отметка для этого события недоступна.',
    'Бұл іс-шараға кіруді белгілеу мүмкін емес.',
  ],
  'Demo connection available': [
    'Демо: соединение доступно',
    'Демо: байланыс бар',
  ],
  'Demo connection unavailable': ['Демо: нет соединения', 'Демо: байланыс жоқ'],
  'Simulate connection failure': [
    'Симулировать сбой связи',
    'Байланыс үзілуін көрсету',
  ],
  'No offline admission. Retry when connected.': [
    'Без связи допуск запрещён. Повторите при подключении.',
    'Байланыссыз кіруге рұқсат жоқ. Қосылғанда қайталаңыз.',
  ],
  'Demo tickets': ['Демо-билеты', 'Демо билеттер'],
  'Ready to scan': ['Готов к сканированию', 'Сканерлеуге дайын'],
  'Position the ticket QR code inside the frame.': [
    'Поместите QR-код билета в рамку.',
    'Билеттің QR кодын жақтауға қойыңыз.',
  ],
  'Camera unavailable. Use manual entry or retry camera access.': [
    'Камера недоступна. Введите код или повторите доступ.',
    'Камера қолжетімсіз. Кодты енгізіңіз немесе қайта көріңіз.',
  ],
  'Retry camera': ['Повторить', 'Қайта көру'],
  'Toggle torch': ['Фонарик', 'Шам'],
  'Switch camera': ['Сменить камеру', 'Камераны ауыстыру'],
  'Manual entry': ['Ввести вручную', 'Қолмен енгізу'],
  'Ticket code': ['Код билета', 'Билет коды'],
  'Verify code': ['Проверить код', 'Кодты тексеру'],
  'Verifying…': ['Проверяем…', 'Тексерілуде…'],
  'Scan next ticket': ['Следующий билет', 'Келесі билет'],
  'Admitted': ['Вход разрешён', 'Кіруге рұқсат'],
  'Already used': ['Уже использован', 'Қолданылған'],
  'Invalid ticket': ['Недействительный билет', 'Жарамсыз билет'],
  'Wrong event': ['Другое событие', 'Басқа іс-шара'],
  'Refunded': ['Возвращён', 'Қайтарылған'],
  'Campaign QR rejected': ['Промо-QR отклонён', 'Науқан QR коды қабылданбады'],
  'Verification unavailable': ['Проверка недоступна', 'Тексеру қолжетімсіз'],
  'No connection': ['Нет соединения', 'Байланыс жоқ'],
  'No internet connection. Check Wi-Fi or mobile data, then scan again.': [
    'Нет интернета. Проверьте Wi-Fi или мобильные данные и отсканируйте снова.',
    'Интернет жоқ. Wi-Fi немесе мобильді деректі тексеріп, қайта сканерлеңіз.',
  ],
  'Do not admit': ['Не пропускать', 'Кіруге рұқсат бермеңіз'],
  'Demo check-in recorded': ['Демо-вход отмечен', 'Демо кіру белгіленді'],
  'No admission recorded': ['Вход не отмечен', 'Кіру белгіленбеді'],
  'Search by name, email or ticket ID': [
    'Имя, почта или номер билета',
    'Аты, пошта немесе билет нөмірі',
  ],
  'No attendees found': ['Участники не найдены', 'Қатысушылар табылмады'],
  'Not checked in': ['Не отмечен', 'Әлі кірмеген'],
  'Check in': ['Отметить вход', 'Кіруді белгілеу'],
  'Undo': ['Отменить', 'Қайтару'],
  'Undo check-in?': [
    'Отменить отметку о входе?',
    'Кіру белгісін қайтару керек пе?',
  ],
  'The ticket will be eligible for admission again. This action is recorded in activity.':
      [
        'Билет снова можно использовать. Действие сохранится в истории.',
        'Билет қайта кіруге жарамды болады. Әрекет тарихта сақталады.',
      ],
  'Cancel': ['Отмена', 'Бас тарту'],
  'Confirm': ['Подтвердить', 'Растау'],
  'Check-in reversed': ['Отметка отменена', 'Кіру белгісі қайтарылды'],
  'No activity yet': ['История пока пуста', 'Әрекеттер әлі жоқ'],
  'Check in a demo ticket to see activity here.': [
    'Отметьте демо-билет для просмотра истории.',
    'Тарихты көру үшін демо билетті белгілеңіз.',
  ],
  'Check-in': ['Вход', 'Кіру'],
  'Reversal': ['Отмена входа', 'Кіруді қайтару'],
  'Today': ['Сегодня', 'Бүгін'],
  'All dates': ['Все даты', 'Барлық күндер'],
  'Seat': ['Место', 'Орын'],
  'Close': ['Закрыть', 'Жабу'],
  'Try again': ['Повторить', 'Қайта көру'],
  'Event unavailable': ['Событие недоступно', 'Іс-шара қолжетімсіз'],
  'Return to events': ['К списку событий', 'Іс-шараларға оралу'],
};

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: ref.watch(localeProvider).languageCode,
          onChanged: (code) {
            if (code != null) ref.read(localeProvider.notifier).set(code);
          },
          items: const [
            DropdownMenuItem(value: 'kk', child: Text('Қазақша')),
            DropdownMenuItem(value: 'ru', child: Text('Русский')),
            DropdownMenuItem(value: 'en', child: Text('English')),
          ],
        ),
      );
}
