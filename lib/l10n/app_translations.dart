import '../../app_state.dart';

class AppTranslations {
  static String translate(AppLanguage language, String source) {
    if (language == AppLanguage.ru) {
      return source;
    }
    if (source == 'г') return 'g';
    final exact = _en[source];
    if (exact != null) {
      return exact;
    }

    for (final entry in _prefixes.entries) {
      if (source.startsWith(entry.key)) {
        return entry.value +
            translate(language, source.substring(entry.key.length));
      }
    }

    var result = source;
    final entries = _en.entries.toList()
      ..sort((a, b) => b.key.length.compareTo(a.key.length));
    for (final entry in entries) {
      if (result.contains(entry.key)) {
        result = result.replaceAll(entry.key, entry.value);
      }
    }
    return result
        .replaceAll(RegExp(r'(?<=\d) г$'), ' g')
        .replaceAll(RegExp(r'(?<=\d) мм$'), ' mm');
  }

  static const Map<String, String> _prefixes = {
    'Сохранено: ': 'Saved: ',
    'Импортировано: ': 'Imported: ',
    'CFG импортирован: ': 'CFG imported: ',
    'Создано: ': 'Created: ',
    'QIDI CFG: ': 'QIDI CFG: ',
    'Списки материалов заблокированы: ': 'Material lists locked: ',
    'Не удалось импортировать .bin: ': 'Could not import .bin: ',
    'Неподдерживаемый размер .bin: ': 'Unsupported .bin size: ',
    'Не удалось сохранить запись: ': 'Could not save record: ',
    'Не удалось экспортировать .bin: ': 'Could not export .bin: ',
    'Не удалось переименовать: ': 'Could not rename: ',
    'Не удалось импортировать CFG: ': 'Could not import CFG: ',
    'CFG: ': 'CFG: ',
    'Текущий адрес: ': 'Current address: ',
    'При первом запуске: СНГ → русский, остальные → английский.':
        'First launch: CIS → Russian, others → English.',
    'Редактирование списков вручную пока не реализовано. QIDI CFG импортируется выше.': 'Manual list editing is not implemented yet. QIDI CFG is imported above.',
    ' материалов · 24 цвета · 2 производителя.':
        ' materials · 24 colors · 2 manufacturers.',
    ' материалов · 22 производителя.': ' materials · 22 manufacturers.',
    'Метка вернула ': 'Tag returned ',
    'NTAG не вернул страницу ': 'NTAG did not return page ',
    'NTAG не подтвердил запись страницы ':
        'NTAG did not confirm write of page ',
    'NTAG вернул ': 'NTAG returned ',
    'Не удалось открыть ссылку: ': 'Could not open the link: ',
    'NTAG213 не поддерживается. Используйте NTAG215 или NTAG216.':
        'NTAG213 is not supported. Use NTAG215 or NTAG216.',
    'Не удалось определить тип метки. Ожидается NTAG215/216, CC: ':
        'Could not detect the tag type. Expected NTAG215/216, CC: ',
    'OpenSpool-метка записана и проверена (':
        'OpenSpool tag written and verified (',
    'Snapmaker-метка записана и проверена (':
        'Snapmaker tag written and verified (',
    'U1 не вернул filament_detected для ToolHead ':
        'U1 did not return filament_detected for ToolHead ',
  };

  static const Map<String, String> _en = {
    'Добавить катушку в Spoolman': 'Add spool to Spoolman',
    'Добавить катушку по NFC': 'Add spool via NFC',
    'Считыватель Spoolman': 'Spoolman reader',
    'Подключите Spoolman, чтобы добавить считанную катушку.':
        'Connect Spoolman to add the scanned spool.',
    'Подключить Spoolman': 'Connect Spoolman',
    'Создать катушку из метки?': 'Create a spool from this tag?',
    'Связать созданную катушку с меткой?': 'Link the new spool to this tag?',
    'Создать катушку': 'Create spool',
    'Связать метку': 'Link tag',
    'Открыть катушку': 'Open spool',
    'Подходящие филаменты в Spoolman': 'Matching filaments in Spoolman',
    'Создать новый филамент': 'Create a new filament',
    'Выберите производителя с таким названием':
        'Choose the vendor with this name',
    'Производитель (необязательно)': 'Vendor (optional)',
    'Название филамента (необязательно)': 'Filament name (optional)',
    'Цвета HEX через запятую (необязательно)':
        'HEX colors, comma separated (optional)',
    'Номинальный вес пластика, г (необязательно)':
        'Nominal filament weight, g (optional)',
    'Введите число больше нуля': 'Enter a number above zero',
    'Укажите значение': 'Enter a value',
    'Выберите филамент или создайте новый.':
        'Select a filament or create a new one.',
    'Выберите производителя из списка.': 'Select a vendor from the list.',
    'Укажите цвет HEX.': 'Enter a HEX color.',
    'Расположение цветов': 'Color layout',
    'По длине': 'Along the length',
    'По сечению': 'Across the cross-section',
    'Выберите расположение цветов': 'Choose a color layout.',
    'г/см³': 'g/cm³',
    'Укажите цвета HEX через запятую.': 'Enter comma-separated HEX colors.',
    'Проверили Spoolman?': 'Checked Spoolman?',
    'Сервер мог сохранить часть данных. Проверьте производителей, филаменты и катушки перед новым добавлением.': 'The server may have saved some data. Check vendors, filaments and spools before starting again.',
    'Начать заново': 'Start again',
    'Проверил, начать заново': 'Checked, start again',
    'Ответ на создание не получен. Не повторяйте добавление, пока не проверите Spoolman.':
        'No creation response received. Check Spoolman before trying again.',
    'Не удалось получить данные Spoolman.': 'Could not load Spoolman data.',
    'Не удалось передать чтение в Spoolman.':
        'Could not report scan to Spoolman.',
    'Метка уже связана с другой записью.':
        'This tag is already linked to another record.',
    'Операция прервана. Проверьте Spoolman перед повтором.':
        'Operation interrupted. Check Spoolman before trying again.',
    'Метка связана с филаментом #': 'Tag is linked to filament #',
    'Метка уже связана с катушкой #': 'Tag is already linked to spool #',
    'Эта метка уже связана с катушкой #':
        'This tag is already linked to spool #',
    'Эта метка уже связана с филаментом #':
        'This tag is already linked to filament #',
    'Производитель #': 'Vendor #',
    'Филамент #': 'Filament #',
    'Катушка #': 'Spool #',
    ' создана. Осталось связать метку.': ' created. Link the tag to finish.',
    ' создан. Осталось создать катушку.':
        ' created. Create the spool to finish.',
    ' создан.': ' created.',
    ' добавлена и связана с NFC-меткой.': ' added and linked to the NFC tag.',
    ' создана без связи. Проверьте её в Spoolman.':
        ' created without a tag link. Check it in Spoolman.',
    'Подтверждена катушка #': 'Confirmed spool #',
    'Подключения': 'Connections',
    'Настроить Moonraker': 'Set up Moonraker',
    'Настроить отправку по Wi-Fi': 'Set up Wi-Fi sending',
    'Запись разрешена': 'Writing enabled',
    'Только чтение': 'Read only',
    'Приложение': 'App',
    'О приложении': 'About',
    'Настроить запись QIDI': 'Set up QIDI writing',
    'Разрешить запись QIDI': 'Allow writing QIDI tags',
    'Valve Oil работает независимо от этой настройки.':
        'This does not affect Valve Oil.',
    'Материалы QIDI': 'QIDI materials',
    'Импортированный список': 'Imported list',
    'Встроенный список': 'Built-in list',
    'Заменить CFG': 'Replace CFG',
    'Импортировать CFG': 'Import CFG',
    'Вернуть встроенный список': 'Restore built-in list',
    'Вернуть встроенный список?': 'Restore the built-in list?',
    'Импортированный CFG будет удалён. Сохранённые метки останутся.':
        'The imported CFG will be removed. Saved tags will be kept.',
    'Вернуть': 'Restore',
    'В CFG нет подходящих материалов.':
        'No usable materials found in the CFG file.',
    'Не удалось импортировать CFG. Проверьте файл.':
        'Could not import the CFG. Check the file.',
    'Проверить и сохранить': 'Check and save',
    'Укажите IP-адрес или имя принтера без порта.':
        'Enter a printer IP address or hostname without the port.',
    'Порт должен быть от 1 до 65535': 'Enter a port from 1 to 65535',
    'Подключите телефон и принтер к одной сети Wi-Fi. Данные передаются по HTTP.': 'Connect the phone and printer to the same Wi-Fi network. Data is sent over HTTP.',
    'Проверить подключение': 'Check connection',
    'Включите NFC в настройках Android.': 'Turn on NFC in Android settings.',
    'На телефоне · импорт .bin': 'On this phone · import .bin',
    'Найти катушку': 'Find a spool',
    'Последние метки': 'Recent tags',
    'Создать метку': 'Create tag',
    'Найти по считанной метке': 'Find by scanned tag',
    'На метке нет данных Valve Oil или QIDI.':
        'No Valve Oil or QIDI data on this tag.',
    'Этот тип метки не поддерживается.': 'This tag type is not supported.',
    'Это другая метка. Приложите считанную метку.':
        'This is a different tag. Tap the tag you scanned.',
    'На метке нет данных OpenSpool или Snapmaker U1.':
        'No OpenSpool or Snapmaker U1 data on this tag.',
    'Не удалось прочитать данные. Держите метку у телефона до окончания чтения.': 'Could not read the data. Hold the tag against the phone until reading finishes.',
    'Не удалось начать чтение. Проверьте NFC и повторите.':
        'Could not start reading. Check NFC and try again.',
    'Сохранить на телефоне': 'Save on phone',
    'Изменить и записать': 'Edit and write',
    'Данные на метке будут заменены.': 'This will replace the data on the tag.',
    'Найти катушку в Spoolman': 'Find spool in Spoolman',
    'Прочитать другую метку': 'Read another tag',
    'Настроить Snapmaker U1': 'Set up Snapmaker U1',
    'Температура и параметры катушки': 'Temperature and spool details',
    'Проверьте диапазон температур.': 'Check the temperature range.',
    'Укажите вес и диаметр больше нуля.':
        'Weight and diameter must be above zero.',
    'Введите цвета в формате #RRGGBB через запятую.':
        'Enter comma-separated #RRGGBB colors.',
    'Профиль': 'Profile',
    'Обновления приложения': 'App updates',
    'Доступно обновление': 'Update available',
    'Проверьте наличие новой версии.': 'Check for a newer version.',
    'Проверяем обновления…': 'Checking for updates…',
    'Установлена актуальная версия.': 'Your app is up to date.',
    'Доступна новая версия.': 'A new version is available.',
    'Скачиваем обновление…': 'Downloading update…',
    'Ожидаем скачивания. Проверьте подключение к интернету.':
        'Waiting to download. Check your internet connection.',
    'Обновление готово к установке.': 'Update ready to install.',
    'Разрешите VO Spool устанавливать обновления в настройках Android.':
        'Allow VO Spool to install updates in Android settings.',
    'APK не прошёл проверку. Скачайте обновление заново.':
        'APK verification failed. Download the update again.',
    'Данные обновления некорректны. Повторите проверку позже.':
        'Invalid update information. Check again later.',
    'GitHub временно ограничил запросы. Повторите проверку позже.':
        'GitHub is temporarily limiting requests. Check again later.',
    'Не удалось сохранить обновление. Проверьте свободное место.':
        'Could not save the update. Check available storage.',
    'Не удалось открыть установщик Android. Повторите попытку.':
        'Could not open the Android installer. Try again.',
    'Не удалось скачать обновление. Проверьте сеть и свободное место.':
        'Could not download the update. Check your connection and storage.',
    'Не удалось проверить обновления. Проверьте подключение к интернету.':
        'Could not check for updates. Check your internet connection.',
    'Обновление сейчас недоступно. Повторите попытку.':
        'Updates are currently unavailable. Try again.',
    'Можно закрыть этот экран — скачивание продолжится.':
        'You can leave this screen. The download will continue.',
    'Скачать обновление': 'Download update',
    'Установить обновление': 'Install update',
    'Разрешить установку': 'Allow installation',
    'Проверить обновления': 'Check for updates',
    'Что нового': 'What’s new',
    'Не удалось сохранить настройку. Повторите попытку.':
        'Could not save this setting. Please try again.',
    'Проверять обновления автоматически': 'Check for updates automatically',
    'Установленная версия: ': 'Installed version: ',
    ' МБ': ' MB',
    'Работа с меткой': 'Working with tag',
    'Не убирайте метку до завершения операции.':
        'Keep the tag in place until the operation finishes.',
    'Данные метки': 'Tag data',
    'Не удалось загрузить сохранённые метки. Файл не изменён.':
        'Could not load saved tags. The file has not been changed.',
    'Не удалось прочитать сохранённые метки. Откройте «Сохранённые метки» и повторите загрузку.':
        'Could not read saved tags. Open Saved tags and retry loading.',
    'Не удалось загрузить настройки приложения.':
        'Could not load app settings.',
    'Не удалось загрузить QIDI CFG.': 'Could not load QIDI CFG.',
    'Не удалось загрузить настройки Snapmaker.':
        'Could not load Snapmaker settings.',
    'Не удалось сбросить CFG. Повторите попытку.':
        'Could not reset CFG. Please try again.',

    'Старые метки QIDI': 'Legacy QIDI tags',
    'Включите «Старые метки QIDI» в настройках.':
        'Enable “Legacy QIDI tags” in Settings.',
    'Чтение метки': 'Read tag',
    'Нажмите «Прочитать метку», затем приложите MIFARE Classic 1K к телефону.':
        'Tap “Read tag”, then hold a MIFARE Classic 1K tag against the phone.',
    'Нажмите «Прочитать метку», затем приложите NTAG215 или NTAG216 к телефону. NTAG213 не поддерживается.': 'Tap “Read tag”, then hold an NTAG215 or NTAG216 against the phone. NTAG213 is not supported.',
    'IP-адрес принтера указан в его сетевых настройках. Spoolman должен быть настроен на принтере.': 'Find the printer IP in its network settings. Spoolman must be configured on the printer.',
    'Spoolman не настроен в Moonraker. Настройте Spoolman на принтере, затем повторите подключение.': 'Spoolman is not configured in Moonraker. Set up Spoolman on the printer, then connect again.',
    'API-ключ (необязательно)': 'API key (optional)',
    'Адрес принтера': 'Printer address',
    'Головка': 'Toolhead',
    'Выбрать профиль': 'Choose profile',
    'Убрать назначение': 'Clear assignment',
    'Назначить': 'Assign',
    'Назначение принтеру': 'Printer assignment',
    'Не назначена слоту': 'Not assigned to a slot',
    'Выбрать слот': 'Choose slot',
    'Назначить слот': 'Assign to a slot',
    'Изменить слот': 'Choose another slot',
    'Свободно': 'Empty',
    'Нет назначения в Spoolman': 'No Spoolman assignment',
    'Катушка вставлена': 'Spool inserted',
    'Катушка не вставлена': 'No spool inserted',
    'Box отключён': 'Box offline',
    'Не удалось проверить подключённые Box. Обновите состояние принтера.':
        'Could not verify connected boxes. Refresh printer status.',
    'Не удалось проверить позиции Box. Обновите состояние принтера.':
        'Could not verify box positions. Refresh printer status.',
    'Число подключённых Box не совпадает с состоянием принтера.':
        'Connected box count conflicts with printer status.',
    'Этот Box больше не подключён. Обновите состояние принтера.':
        'This box is no longer online. Refresh printer status.',
    'Сначала уберите назначение катушки со всех слотов.':
        'Clear this spool from every printer slot first.',
    'Состояние принтера недоступно. Обновите данные и повторите.':
        'Printer slot status is unavailable. Refresh and try again.',
    'Не удалось проверить слоты принтера. Повторите попытку.':
        'Could not verify printer slots. Try again.',
    'В архив': 'Archive',
    'Вернуть из архива': 'Restore from archive',
    'Удалить катушку': 'Delete spool',
    'Вернуть катушку из архива?': 'Restore this spool?',
    'Отправить катушку в архив?': 'Archive this spool?',
    'Удалить катушку навсегда?': 'Permanently delete this spool?',
    ' снова появится среди активных. Назначение слоту не изменится.': ' will appear among active spools. Printer assignments will not change.',
    ' останется в Spoolman вместе с NFC-связями, но исчезнет из списка активных.': ' will stay in Spoolman with its NFC links, but disappear from the active list.',
    ' будет удалена из Spoolman без возможности восстановления. Её NFC-связи исчезнут; филамент и производитель останутся.': ' will be permanently deleted from Spoolman. Its NFC links will be removed; the filament and vendor will remain.',
    'Spoolman не подтвердил изменение архива. Обновите данные.':
        'Spoolman did not confirm the archive change. Refresh the data.',
    'Данные изменились на сервере. Обновите катушку перед удалением.':
        'The spool changed on the server. Refresh before deleting it.',
    'Не удалось проверить удаление. Обновите список в Spoolman перед повтором.':
        'Could not verify deletion. Check Spoolman before trying again.',
    'Катушка осталась в Spoolman. Обновите данные перед повтором.':
        'The spool is still in Spoolman. Refresh before trying again.',
    'Назначено этой катушке': 'Assigned to this spool',
    'Подключить принтер': 'Connect printer',
    'Назначение слота изменилось. Обновите состояние и подтвердите заново.':
        'The slot assignment changed. Refresh and confirm again.',
    'Не удалось получить состояние принтера.':
        'Could not retrieve printer status',

    "Название на метке": "Name on tag",
    "Название должно занимать 1–28 байт UTF-8":
        "Name must use 1–28 UTF-8 bytes",
    "Переместить цвет вверх": "Move color up",
    "Цвета (до 4)": "Colors (up to 4)",
    "Добавить цвет": "Add color",
    "Удалить цвет": "Remove color",
    "Добавлено": "Added",
    "Данные изменились на сервере. Обновите катушку перед редактированием.":
        "Data changed on the server. Refresh before editing.",
    "У филамента не задан цвет. Укажите его в Spoolman перед переносом.":
        "Set the filament color in Spoolman before importing.",
    "Формат метки поддерживает не больше четырёх цветов.":
        "This tag format supports up to four colors.",
    "Некорректный цвет в Spoolman.": "Invalid color in Spoolman.",
    "Valve Oil не хранит прозрачность цвета. Измените цвет или используйте OpenSpool U1.": "Valve Oil does not store transparency. Change the color or use OpenSpool U1.",
    "Стандартный OpenSpool хранит один цвет. Выберите профиль U1 для многоцветного пластика.": "Standard OpenSpool stores one color. Choose U1 for multicolor filament.",
    "OpenSpool U1 хранит одну прозрачность для всех цветов.":
        "OpenSpool U1 stores one alpha value for all colors.",
    "У филамента не задан материал.": "The filament has no material.",
    "Для U1 укажите номинальный вес филамента и диаметр в Spoolman.":
        "For U1, set nominal filament weight and diameter in Spoolman.",
    "Доступ запрещён. Проверьте API-ключ Moonraker.":
        "Access denied. Check the Moonraker API key.",
    "Объект или функция не найдены. Проверьте версии Spoolman и Valve Oil.": "Object or feature not found. Check the Spoolman and Valve Oil versions.",
    "Эта NFC-метка уже связана с другой катушкой. Связь не изменена.":
        "This NFC tag already belongs to another spool. No link was changed.",
    "Spoolman отклонил значения полей. Проверьте введённые данные.":
        "Spoolman rejected the field values. Check your input.",
    "Принтер не подключён к Spoolman.":
        "The printer is not connected to Spoolman.",
    "Вес должен быть неотрицательным числом.":
        "Weight must be a nonnegative number.",
    "Spoolman не подтвердил привязку метки.":
        "Spoolman did not confirm the tag link.",
    "Ответ на запись не получен. Обновите данные перед повтором: изменение могло сохраниться.": "No write response received. Refresh before retrying: the change may have been saved.",
    "Принтер не ответил вовремя.": "The printer did not respond in time.",
    "Ответ сервера слишком большой.": "The server response is too large.",

    "Создано": "Created",
    "Филамент": "Filament",
    "ID филамента": "Filament ID",
    "ID производителя": "Vendor ID",
    "Название": "Name",
    "Плотность, г/см³": "Density, g/cm³",
    "Цена": "Price",
    "Валюта": "Currency",
    "Номинальный вес пластика, г": "Nominal filament weight, g",
    "Начальный вес пластика, г": "Initial filament weight, g",
    "Вес пустой катушки, г": "Empty spool weight, g",
    "Остаток, г": "Remaining weight, g",
    "Израсходовано, г": "Used weight, g",
    "Остаток, мм": "Remaining length, mm",
    "Израсходовано, мм": "Used length, mm",
    "Первое использование": "First used",
    "Последнее использование": "Last used",
    "Комментарий": "Comment",
    "Расположение": "Location",
    "Партия": "Lot number",
    "Артикул": "Article number",
    "Внешний ID": "External ID",
    "В архиве": "Archived",
    "Цвет HEX (RGB/RGBA)": "HEX color (RGB/RGBA)",
    "Цвета HEX через запятую": "HEX colors, comma separated",
    "Направление цветов": "Color direction",
    "Температура сопла, °C": "Nozzle temperature, °C",
    "Температура стола, °C": "Bed temperature, °C",
    "Дополнительные поля": "Custom fields",
    "Метки": "Tags",
    "Формат": "Format",
    "ID катушки": "Spool ID",
    "Последнее чтение": "Last seen",
    "Обязательное поле": "Required field",
    "Введите допустимое число": "Enter a valid number",
    "Дата: YYYY-MM-DD или ISO 8601": "Date: YYYY-MM-DD or ISO 8601",
    "Цвет: 6 или 8 шестнадцатеричных цифр без #":
        "Color: 6 or 8 hexadecimal digits without #",
    "Укажите один цвет": "Enter one color",
    "Диапазон: минимум .. максимум": "Range: minimum .. maximum",
    "Минимум больше максимума": "Minimum exceeds maximum",
    "Этот тип поля не поддерживается": "This field type is not supported",
    "Измените либо остаток, либо израсходованный вес, но не оба сразу":
        "Change remaining or used weight, not both at once",
    "Выберите значение дополнительного поля": "Select a custom field value",
    "Не задано": "Not set",
    "Изменить данные": "Edit data",
    "Подготовить метку": "Prepare tag",
    "Связать NFC-метку": "Link NFC tag",
    "Добавить ещё NFC-метку": "Add another NFC tag",
    "Внешняя катушка": "External spool",
    "Подтвердить": "Confirm",
    "Не удалось выполнить операцию. Обновите данные перед повтором.":
        "Operation failed. Refresh before retrying.",
    "Принтер печатает или приостановлен.": "The printer is printing or paused.",
    "Убрать назначение катушки?": "Clear spool assignment?",
    "Назначить катушку слоту?": "Assign spool to slot?",
    "Для запоминания NFC-метки сначала дайте Box прочитать её в этом слоте.":
        "To remember the NFC tag, let the Box read it in this slot first.",
    "Вес катушки с пластиком, г": "Gross spool weight, g",
    "Изменить общие данные?": "Edit shared data?",
    "Изменение затронет все катушки с этим филаментом или производителем.":
        "This affects all spools using this filament or vendor.",
    "Связать NFC-метку?": "Link NFC tag?",
    "Связь сохраняется в Spoolman. Назначение слоту Valve Oil выполняется отдельно.":
        "The link is saved in Spoolman. Valve Oil slot assignment is separate.",
    "Формат метки": "Tag format",
    'Показывать при записи метки': 'Show when writing a tag',
    "Выберите профиль Valve Oil": "Choose a Valve Oil profile",
    "Выбрать": "Select",
    "API-ключ Moonraker (необязательно)": "Moonraker API key (optional)",
    "Не удалось сохранить подключение.": "Could not save the connection.",
    "Не удалось прочитать сохранённый ключ. Подключитесь заново.":
        "Could not read the saved key. Reconnect.",
    'Приложите метку к телефону': 'Hold the tag against your phone',
    'Ожидание NFC-метки': 'Waiting for an NFC tag',
    'Найти по метке': 'Find by tag',
    'Подключение Spoolman': 'Connect Spoolman',
    'Катушки': 'Spools',
    'Подключение': 'Connection',
    'Найти': 'Search',
    'Включая архив': 'Include archived',
    'По запросу ничего не найдено.': 'No matching spools.',
    'В Spoolman пока нет катушек.': 'No spools in Spoolman yet.',
    'Нет активных катушек.': 'No active spools.',
    'Сбросить поиск': 'Clear search',
    'Состояние принтера недоступно': 'Printer status unavailable',
    'Принтер': 'Printer',
    'Нет активной катушки': 'No active spool',
    'Слот принтера': 'Printer slot',
    'К этой метке не привязана катушка.': 'No spool is linked to this tag.',
    'Приложите метку к телефону или отмените ожидание.':
        'Hold the tag against your phone or cancel.',
    'Не удалось обнаружить NFC-метку. Приложите её к телефону и повторите.':
        'No NFC tag was detected. Hold it against your phone and try again.',
    'Ожидание NFC-метки отменено.': 'NFC tag wait cancelled.',
    "Считывается только UID. Данные метки не изменяются.":
        "Only the UID is read. Tag contents are unchanged.",
    "Не удалось прочитать UID. Приложите метку ещё раз.":
        "Could not read UID. Hold the tag again.",
    "Загружен слот": "Loaded slot",
    "Активная катушка": "Active spool",
    "Ожидают отправки": "Pending reports",
    "На странице": "On this page",
    "Всего катушек": "Total spools",
    "Без названия": "Unnamed",
    "Spoolman должен быть настроен на принтере. Укажите адрес Moonraker.": "Uses this printer’s Moonraker proxy; Moonraker must already have Spoolman configured.",
    "Поиск по названию филамента": "Search spool inventory",
    "Показывать архивные катушки": "Include archived spools",
    "Архивные катушки нельзя назначить принтеру.":
        "Archived spools remain visible but cannot be assigned.",
    "Обновить": "Refresh",
    "Назад": "Previous",
    "Далее": "Next",
    "Нажмите «Обновить», чтобы загрузить катушки.":
        "Tap Refresh to load spools.",
    "Катушки не найдены.": "No matching spools.",
    "Адрес Moonraker": "Moonraker URL",
    "Подключить": "Connect",
    "Spoolman подключён": "Server connected",
    "Spoolman недоступен": "Server disconnected",
    "Состояние принтера ещё не загружено.":
        "Printer status has not been loaded.",
    "Учёт настроен для активной катушки Moonraker.":
        "Accounting is active for Moonraker’s current spool.",
    "Нет активной катушки для учёта расхода.": "Usage tracking is not active.",
    "Архивную катушку нельзя назначить принтеру.":
        "Archived spools cannot be assigned.",
    "Изменить катушку": "Edit spool",
    "Взвесить катушку": "Correct measured weight",
    "Изменить филамент": "Edit shared filament",
    "Изменить производителя": "Edit shared vendor",
    "Слоты принтера": "Printer slot binding",
    "Выберите слот. Повторный выбор назначенного слота убирает связь.":
        "VO Box binding is separate from Spoolman hardware tag linking.",
    "Укажите адрес Moonraker с http:// или https://.":
        "Enter an http:// or https:// Moonraker address.",
    "Spoolman вернул некорректный список катушек.":
        "Spoolman returned an invalid spool list.",
    "Spoolman вернул некорректные описания дополнительных полей.":
        "Spoolman returned invalid custom field definitions.",
    "На принтере не найден модуль vo_spoolman.":
        "Valve Oil Spoolman module is not installed on this printer.",
    "Принтер не подтвердил назначение катушки.":
        "The printer did not confirm the requested slot assignment.",
    "Moonraker вернул некорректный ответ.": "Moonraker returned invalid JSON.",
    "Принтер вернул некорректный ответ.": "The printer returned invalid JSON.",
    "Не удалось подключиться к принтеру. Проверьте адрес Moonraker.":
        "Could not reach the printer. Check the Moonraker address.",
    "Spoolman вернул некорректные данные.":
        "Spoolman returned an invalid object.",
    "Запрос к Moonraker не выполнен.": "Moonraker request failed.",

    'Метки филамента': 'Filament tags',
    'Температура сопла': 'Nozzle temperature',
    'Катушка': 'Spool',
    'Сохранённая метка': 'Saved tag',
    'Исходный код на GitHub': 'Source code on GitHub',
    'Лицензии': 'Licenses',
    'Сбросить CFG?': 'Reset CFG?',
    'Будут восстановлены встроенные списки QIDI. Сохранённые метки останутся.':
        'The built-in QIDI lists will be restored. Saved tags will be kept.',
    'Не удалось удалить запись: ': 'Could not delete record: ',
    'Все производители': 'All manufacturers',
    'Для принтеров с Valve Oil.': 'For printers running Valve Oil.',
    'Для стандартных меток QIDI с индексами материалов.':
        'For standard QIDI tags with indexed materials.',
    'Приложите MIFARE Classic 1K к телефону.':
        'Hold a MIFARE Classic 1K tag against the phone.',
    'VO Spool': 'VO Spool',
    'NFC': 'NFC',
    'Проверить NFC': 'Check NFC',
    'NFC доступен': 'NFC is available',
    'Можно читать и записывать метки.': 'Tags can be read and written.',
    'NFC выключен': 'NFC is off',
    'Включите NFC в настройках Android и нажмите «Проверить».':
        'Turn on NFC in Android settings and tap “Check”.',
    'NFC не поддерживается': 'NFC is not supported',
    'Этот телефон не умеет работать с NFC-метками.':
        'This phone cannot work with NFC tags.',
    'Не удалось проверить NFC': 'Could not check NFC',
    'Нажмите «Проверить», чтобы попробовать снова.':
        'Tap “Check” to try again.',
    'Проверка NFC…': 'Checking NFC…',
    'Определяю доступность NFC на телефоне.':
        'Checking NFC availability on this phone.',
    'Выполняется NFC-операция': 'NFC operation in progress',
    'Держите метку до завершения операции.':
        'Hold the tag until the operation finishes.',
    'Поддерживаемые метки': 'Supported tags',
    'NTAG215 или NTAG216. NTAG213 не поддерживается.':
        'NTAG215 or NTAG216. NTAG213 is not supported.',
    'Сохранение меток, импорт и экспорт .bin, а также отправка на Snapmaker U1 работают без прикладывания метки.': 'Saving tags, .bin import/export, and sending to Snapmaker U1 work without tapping a tag.',
    'Отправка по Wi-Fi не требует NFC. Телефон и принтер должны быть в одной сети. Используется HTTP.': 'Wi-Fi sending does not require NFC. Phone and printer must be on the same network. HTTP is used.',
    'NFC недоступен — чтение и запись метки выключены.':
        'NFC is unavailable — tag reading and writing are disabled.',
    'NFC недоступен — чтение и запись метки выключены. Сохранение и отправка на U1 работают.': 'NFC is unavailable — tag reading and writing are disabled. Saving and sending to U1 still work.',
    'Приложите QIDI-метку к телефону и нажмите «Прочитать метку».':
        'Place a QIDI tag on the phone and tap “Read tag”.',
    'Приложите NTAG215/216 с OpenSpool-записью к телефону и нажмите «Прочитать метку».': 'Place an NTAG215/216 with an OpenSpool record on the phone and tap “Read tag”.',
    'NFC недоступен.': 'NFC is unavailable.',
    'Уже выполняется другая NFC-операция. Дождитесь завершения.':
        'Another NFC operation is already running. Wait for it to finish.',
    'Это не MIFARE Classic 1K. Приложите QIDI-метку к телефону.':
        'This is not MIFARE Classic 1K. Place a QIDI tag on the phone.',
    'Это не NTAG215/216. Приложите подходящую метку к телефону.':
        'This is not NTAG215/216. Place a suitable tag on the phone.',
    'Не удалось прочитать или записать QIDI-метку. Проверьте, что это MIFARE Classic 1K, и держите метку у телефона. Ошибка: ': 'Could not read or write the QIDI tag. Make sure it is MIFARE Classic 1K and hold the tag against the phone. Error: ',
    'Не удалось прочитать или записать OpenSpool-метку. Проверьте, что это NTAG215/216, и держите метку у телефона. Ошибка: ': 'Could not read or write the OpenSpool tag. Make sure it is NTAG215/216 and hold the tag against the phone. Error: ',
    'NTAG вернул неполную CC-страницу.': 'NTAG returned an incomplete CC page.',
    'NTAG вернул неполный заголовок.': 'NTAG returned an incomplete header.',
    'Не удалось аутентифицировать сектор ': 'Could not authenticate sector ',
    'Не удалось открыть ссылку': 'Could not open the link',
    'Порт должен быть числом': 'Port must be a number',
    'Метка': 'Tag',
    'Данные': 'Data',
    'Настройки': 'Settings',
    'Читать': 'Read',
    'Записать': 'Write',
    'Чтение QIDI-метки': 'Read QIDI tag',
    'MIFARE Classic 1K, блок 4, ключ A FFFFFFFFFFFF.':
        'MIFARE Classic 1K, block 4, key A FFFFFFFFFFFF.',
    'Прочитать метку': 'Read tag',
    'Читаю…': 'Reading…',
    'Метка прочитана': 'Tag read',
    'Запись QIDI-метки': 'Write QIDI tag',
    'Запись Valve Oil': 'Write Valve Oil tag',
    'Выберите материал, бренд и цвет для QIDI Box.':
        'Choose a material, brand, and color for QIDI Box.',
    'Valve Oil': 'Valve Oil',
    'QIDI legacy': 'QIDI legacy',
    'Материал или бренд': 'Material or brand',
    'Ничего не найдено': 'No matches found',
    'Другие форматы меток не перезаписываются.':
        'Other tag formats are not overwritten.',
    'Будут записаны блоки 4–6; имя Valve Oil будет удалено.':
        'Blocks 4–6 will be written; the Valve Oil name will be cleared.',
    'Будут записаны блок 4 и нули в байтах 3–15.':
        'Block 4 will be written; bytes 3–15 will be zeroed.',
    'Модель принтера': 'Printer model',
    'Материал': 'Material',
    'Цвет': 'Color',
    'Цвет (color_hex)': 'Color (color_hex)',
    'Выбор цвета': 'Select color',
    'Свой HEX': 'Custom HEX',
    'Применить': 'Apply',
    'Некорректный HEX': 'Invalid HEX',
    'Производитель': 'Manufacturer',
    'Предпросмотр блока 4': 'Block 4 preview',
    'Записать метку': 'Write tag',
    'Записываю…': 'Writing…',
    'Новая метка': 'New tag',
    'Прочитано': 'Read result',
    'Блок 4': 'Block 4',
    'Чтение OpenSpool': 'Read OpenSpool',
    'Чтение Snapmaker U1': 'Read Snapmaker U1',
    'NTAG215/216, CC E1 10 3E 00 / E1 10 6D 00, MIME application/json.':
        'NTAG215/216, CC E1 10 3E 00 / E1 10 6D 00, MIME application/json.',
    'OpenSpool-метка прочитана': 'OpenSpool tag read',
    'Snapmaker-метка прочитана': 'Snapmaker tag read',
    'Запись OpenSpool': 'Write OpenSpool',
    'Запись Snapmaker U1': 'Write Snapmaker U1',
    'JSON/NDEF будет записан в пользовательские страницы NTAG215/216.':
        'JSON/NDEF will be written to the NTAG215/216 user pages.',
    'Версия данных': 'Data version',
    'Бренд': 'Brand',
    'Подтип (subtype)': 'Subtype',
    'Подтип': 'Subtype',
    'Нет': 'None',
    'Сопло min, °C': 'Nozzle min, °C',
    'Сопло max, °C': 'Nozzle max, °C',
    'Стол min, °C': 'Bed min, °C',
    'Стол max, °C': 'Bed max, °C',
    'Сопло': 'Nozzle',
    'Стол': 'Bed',
    'Вес': 'Weight',
    'Диаметр': 'Diameter',
    'Доп. цвета': 'Extra colors',
    'Alpha': 'Alpha',
    'Alpha / прозрачность': 'Alpha / transparency',
    'Прозрачность:': 'Transparency:',
    '0% — непрозрачный, 100% — прозрачный': '0% — opaque, 100% — transparent',
    'Вес, г': 'Weight, g',
    'Диаметр, мм': 'Diameter, mm',
    'Доп. цвета через запятую': 'Extra colors, comma separated',
    'JSON для записи': 'JSON to write',
    'OpenSpool-метка записана и проверена':
        'OpenSpool tag written and verified',
    'Отправить на U1': 'Send to U1',
    'Сохранённые метки': 'Saved tags',
    'Импорт .bin': 'Import .bin',
    'Пока нет сохранённых меток': 'No saved tags yet',
    'Имя записи': 'Record name',
    'Отмена': 'Cancel',
    'Сохранить': 'Save',
    'Удалить запись?': 'Delete record?',
    'Удалить': 'Delete',
    'Переименовать': 'Rename',
    'Записать на метку': 'Write to tag',
    'Экспорт .bin': 'Export .bin',
    'Экспорт .bin (540)': 'Export .bin (540)',
    'Экспорт .bin (924)': 'Export .bin (924)',
    'Snapmaker U1': 'Snapmaker U1',
    'Host / IP': 'Host / IP',
    'Порт': 'Port',
    'Проверить': 'Check',
    'Связь с U1 установлена': 'U1 connection established',
    'Snapmaker U1 не отвечает. Проверьте, что принтер включён, host/port верны и телефон в той же Wi-Fi сети.': 'Snapmaker U1 is not responding. Make sure the printer is on, host/port are correct, and the phone is on the same Wi-Fi network.',
    'Нет связи со Snapmaker. Проверьте Wi-Fi и host/port.':
        'No connection to Snapmaker. Check Wi-Fi and host/port.',
    'Snapmaker вернул ошибку HTTP ': 'Snapmaker returned HTTP error ',
    'Не удалось связаться со Snapmaker. Проверьте настройки и сеть.':
        'Could not reach Snapmaker. Check the settings and network.',
    'Повторить': 'Retry',
    'Пусто': 'Empty',
    'Загружено': 'Loaded',
    'Отправить': 'Send',
    'Закрыть': 'Close',
    'Отправить на Snapmaker U1': 'Send to Snapmaker U1',
    'В ToolHead уже обнаружен филамент. Перезаписать данные?':
        'Filament is already detected in this ToolHead. Overwrite the data?',
    'Перезаписать': 'Overwrite',
    'Данные отправлены в U1': 'Data sent to U1',
    'Язык / Language': 'Language',
    'Русский': 'Russian',
    'Списки': 'Lists',
    'QIDI CFG не импортирован': 'QIDI CFG is not imported',
    'Можно импортировать officiall_filas_list.cfg с принтера.':
        'You can import officiall_filas_list.cfg from the printer.',
    'Импорт .cfg': 'Import .cfg',
    'Сбросить': 'Reset',
    'Импорт QIDI .cfg': 'Import QIDI .cfg',
    'CFG сброшен, используются встроенные списки':
        'CFG reset; built-in lists are used',
    'Метка записана и проверена': 'Tag written and verified',
    'QIDI-метка записана и проверена': 'QIDI tag written and verified',
    'Файл сохранён': 'File saved',
    'импортированный список': 'imported list',
    'материалов': 'materials',
    'цвета': 'colors',
    'производителя.': 'manufacturers.',
    'производителей.': 'manufacturers.',
    ' брендов.': ' brands.',
    'QIDI legacy: ': 'QIDI legacy: ',
    'активных слотов': 'active slots',
    'занят': 'busy',
    'будет удалена.': 'will be deleted.',
    'Проверка после записи OpenSpool не совпала.':
        'OpenSpool write verification failed.',
    'Проверка после записи не совпала.': 'Write verification failed.',
    'Метка содержит данные другого формата в блоках 4–6. Запись отменена.':
        'The tag has another data format in blocks 4–6. Writing was cancelled.',
    'В блоке Valve Oil нет цвета.': 'Valve Oil block has no color.',
    'Не удалось получить статус U1': 'Could not get U1 status',
    'В ответе U1 нет filament_detect.info':
        'U1 response has no filament_detect.info',
    'ToolHead должен быть от 1 до 4': 'ToolHead must be from 1 to 4',
    'Не удалось проверить датчик филамента': 'Could not read filament sensor',
    'U1 не принял данные': 'U1 rejected the data',
    'U1 вернул некорректный JSON': 'U1 returned invalid JSON',
    'неизвестно': 'unknown',
    'импортирован': 'imported',
    'Сохранить QIDI .bin': 'Save QIDI .bin',
    'Сохранить OpenSpool .bin': 'Save OpenSpool .bin',
    'Неподдерживаемый размер .bin': 'Unsupported .bin size',
    'Ожидается 1024 (QIDI), 540 (NTAG215) или 924 (NTAG216).':
        'Expected 1024 (QIDI), 540 (NTAG215), or 924 (NTAG216).',
    'байт вместо': 'bytes instead of',
    'QIDI': 'QIDI',
    'OpenSpool': 'OpenSpool',
  };
}
