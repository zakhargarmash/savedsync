import 'dart:io';

/// Two languages for v1. Russian if Windows is Russian, English otherwise.
class T {
  T._(this.ru);
  final bool ru;
  static final T of = T._(Platform.localeName.toLowerCase().startsWith('ru'));

  String _(String en, String r) => ru ? r : en;

  String get appName => 'SavedSync';
  String get minimize => _('Minimize', 'Свернуть');
  String get close => _('Close', 'Закрыть');
  String get back => _('Back', 'Назад');
  String get settings => _('Settings', 'Настройки');

  // Sign in
  String get signInTitle => _('Sign in with Telegram', 'Войдите через Telegram');
  String get signInSub => _('Scan the code with the phone where Telegram is open.',
      'Отсканируйте код телефоном, на котором открыт Telegram.');
  String get step1 => _('Open Telegram on your phone', 'Откройте Telegram на телефоне');
  String get step2 => _(
      'Settings → Devices → Link Desktop Device', 'Настройки → Устройства → Подключить устройство');
  String get step3 => _('Point the camera at this code', 'Наведите камеру на код');
  String get usePhone => _('Use phone number instead', 'Войти по номеру телефона');
  String get trustLine => _('Only touches your Saved Messages. Open source on GitHub.',
      'Программа работает только с вашим «Избранным». Код открыт на GitHub.');
  String get phoneTitle => _('Your phone number', 'Ваш номер телефона');
  String get phoneSub => _('With country code, the one your Telegram uses.',
      'С кодом страны — тот, на который зарегистрирован Telegram.');
  String get phoneLabel => _('Phone number', 'Номер телефона');
  String get sendCode => _('Send code', 'Отправить код');
  String get codeTitle => _('Enter the code', 'Введите код');
  String codeSub(String phone) =>
      _('We sent it to your Telegram at $phone.', 'Мы отправили его в Telegram на номер $phone.');
  String get changeNumber => _('Change number', 'Изменить номер');
  String get codeLabel => _('Code from Telegram', 'Код из Telegram');
  String get codeAuto => _('You’ll be signed in as soon as all digits are in',
      'Войдём сами, как только введёте все цифры');
  String get passwordTitle => _('Cloud password', 'Облачный пароль');
  String passwordSub(String hint) => hint.isEmpty
      ? _('Your account is protected with a password.', 'Ваш аккаунт защищён паролем.')
      : _('Hint: $hint', 'Подсказка: $hint');
  String get passwordLabel => _('Password', 'Пароль');
  String get signIn => _('Sign in', 'Войти');
  String get wrongCode =>
      _('Wrong code. Check it and try again.', 'Неверный код. Проверьте и попробуйте снова.');
  String get wrongPassword => _('Wrong password. Try again.', 'Неверный пароль. Попробуйте снова.');
  String get loading => _('Connecting to Telegram…', 'Подключаюсь к Telegram…');

  // Home
  String downloading(int i, int n) => _('Downloading $i of $n', 'Скачиваю $i из $n');
  String sending(int i, int n) => _('Sending $i of $n', 'Отправляю $i из $n');
  String get eta => _('about', 'ещё около');
  String get pause => _('Pause', 'Пауза');
  String get resume => _('Resume', 'Продолжить');
  String get paused => _('Paused', 'На паузе');
  String get pausedSub => _('New files will wait in Telegram', 'Новые файлы подождут в Telegram');
  String get watching => _('Watching Saved Messages', 'Слежу за «Избранным»');
  String get watchingSub => _('New files download on their own', 'Новые файлы скачаются сами');
  String get offline => _('Can’t reach Telegram', 'Нет связи с Telegram');
  String get offlineSub => _('Check your internet or VPN. Reconnecting on its own',
      'Проверьте интернет или VPN. Переподключаюсь сам');
  String get retry => _('Retry', 'Повторить');
  String get fromTelegram => _('From Telegram', 'Из Telegram');
  String get toPhone => _('To phone', 'В телефон');
  String get dropHere => _('drop files here', 'киньте файл сюда');
  String get open => _('Open', 'Открыть');
  String get recent => _('Recent', 'Последние');
  String get emptyTitle =>
      _('Send files to your Saved Messages', 'Отправьте файлы себе в «Избранное»');
  String get emptySub => _(
      'They’ll land in “From phone”. Send photos as files so they arrive uncompressed.',
      'Они появятся в папке «С телефона». Фото шлите как файл — так они придут без сжатия.');
  String get justNow => _('just now', 'только что');
  String minAgo(int m) => _('$m min ago', '$m мин назад');
  String hAgo(int h) => _('$h h ago', '$h ч назад');
  String get downloaded => _('Downloaded', 'Скачан');
  String get sentToPhone => _('Sent to phone', 'Отправлен в телефон');

  // Settings
  String get folders => _('Folders', 'Папки');
  String get saveTo => _('Save downloads to', 'Скачивать из Telegram в');
  String get sendFrom => _('Send to phone from', 'Отправлять в телефон из');
  String get change => _('Change', 'Изменить');
  String get telegram => 'Telegram';
  String get deleteAfter =>
      _('Delete from Saved Messages after download', 'Удалять из «Избранного» после скачивания');
  String get deleteAfterSub => _('Only downloaded files. Texts and links stay',
      'Только скачанные файлы. Текст и ссылки останутся');
  String get startup => _('Startup', 'Запуск');
  String get startWithWindows => _('Start with Windows', 'Запускать вместе с Windows');
  String get keepInTray => _('Keep running in tray when closed', 'При закрытии сворачивать в трей');
  String get keepInTraySub => _('Otherwise downloads stop', 'Иначе программа перестанет скачивать');
  String get account => _('Account', 'Аккаунт');
  String get signOut => _('Sign out', 'Выйти');

  // Tray
  String get trayOpen => _('Open SavedSync', 'Открыть окно');
  String get trayOpenFolder => _('Open “From phone” folder', 'Открыть папку «С телефона»');
  String get trayQuit => _('Quit', 'Выйти');

  String get folderFromPhone => _('From phone', 'С телефона');
  String get folderToPhone => _('To phone', 'В телефон');
  String get sentSubfolder => _('Sent', 'Отправлено');

  String size(int bytes) {
    const kb = 1024, mb = kb * 1024, gb = mb * 1024;
    String f(double v) => (ru ? v.toStringAsFixed(1).replaceAll('.', ',') : v.toStringAsFixed(1));
    if (bytes >= gb) return '${f(bytes / gb)} ${_('GB', 'ГБ')}';
    if (bytes >= mb) return '${f(bytes / mb)} ${_('MB', 'МБ')}';
    return '${(bytes / kb).ceil()} ${_('KB', 'КБ')}';
  }
}
