# VO Spool

Чтение и запись меток филамента через NFC телефона: Valve Oil, OpenSpool и Snapmaker U1. Управление катушками в Spoolman через Moonraker.

[Скачать APK](https://github.com/krolbot/Valve-Oil-Spool/releases/latest) · [English](README.md)

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/icon.png" alt="VO Spool" width="220">
</p>

## Возможности

- **Valve Oil:** каталог материалов, поиск по названию и производителю, до четырёх цветов на метке.
- **OpenSpool и Snapmaker U1:** чтение и запись NTAG215/216, отправка данных на U1 по Wi-Fi.
- **Spoolman:** поиск и редактирование катушек, привязка NFC-меток, назначение катушки в слот принтера.
- **Сохранённые метки:** повторная запись, переименование, импорт и экспорт `.bin`.
- **Старые метки QIDI:** отдельный режим с импортом CFG, включается в настройках.
- Русский и английский интерфейс, обновления приложения из GitHub Releases.

## Совместимость

- Android-телефон с NFC. Для Valve Oil и старых меток QIDI нужна поддержка **MIFARE Classic 1K** — она есть не у всех NFC-модулей.
- Каталог Valve Oil рассчитан на принтер с прошивкой Valve Oil.
- Для OpenSpool и Snapmaker U1 нужны **NTAG215** или **NTAG216**. NTAG213 и официальные RSA-метки Snapmaker не поддерживаются.
- Для отправки на Snapmaker U1 телефон и принтер должны быть в одной сети. Соединение — HTTP, порт по умолчанию `7125`, без авторизации.

## Метки

На главном экране приложите метку к телефону: чтение начнётся без нажатия кнопки. **«Прочитать метку»** также запускает ожидание метки. VO Spool определит формат; из результата можно сохранить данные или найти катушку в Spoolman без повторного сканирования.

**Записать метку** — выберите формат, материал и цвет. Нажмите **«Проверить и записать»**, сверьте данные и подтвердите запись. Держите метку у телефона до окончания проверки.

**Сохранить на телефоне** работает без NFC. В разделе **«Сохранённые метки»** можно повторить запись, импортировать или экспортировать `.bin`.

Для отправки на U1 укажите адрес и порт в **«Настройки → Snapmaker U1»**. Отправить данные можно из формы U1 или сохранённой записи.

## Spoolman

В разделе **Spoolman** укажите адрес Moonraker принтера, например `http://<адрес-принтера>:7125`. На принтере должна быть настроена интеграция Moonraker со Spoolman.

[Подключение, поиск по NFC и назначение катушек](docs/spoolman.md).

## Форматы

- **Valve Oil:** MIFARE Classic 1K, блоки 4–6. ID материала `QF`, от одного до четырёх RGB-цветов и имя до 28 байт UTF-8. [Каталог и структура метки](docs/valve_oil_catalog.md).
- **Старые QIDI:** блок 4, `[material_id, color_id, manufacturer_id, 0, …]`. При записи очищаются блоки 5–6. [Включение режима и CFG](docs/legacy-qidi.md).
- **OpenSpool:** NDEF с MIME `application/json`, `protocol: "openspool"`, `version: "1.0"`. Профиль U1 добавляет подтип, прозрачность, температуры, вес, диаметр и дополнительные цвета.
- **Дампы `.bin`:** MIFARE Classic — 1024 байта, NTAG215 — 540 байт, NTAG216 — 924 байта.

Записи и настройки хранятся на телефоне. Сетевые подключения используются для Spoolman, Snapmaker U1 и обновлений.

## Сборка

Flutter `3.50.3`, Java 17, Android SDK.

```sh
flutter pub get
flutter build apk --release
```

Для release-сборки нужен `android/key.properties` с параметрами ключа подписи. [Сборка и выпуск APK](docs/releases.md).

## Исходные проекты

- [NFC-Spool](https://github.com/kompumaster/NFC-Spool) — основа приложения.
- [Valve Oil](https://github.com/thelegendtubaguy/Valve-Oil) — каталог материалов и формат меток.
- [BoxRFID-Touch](https://github.com/TinkerBarn/BoxRFID-Touch) — форматы QIDI и OpenSpool.
- [OpenSpool](https://github.com/spuder/openspool) и [U1-RFID](https://github.com/DnG-Crafts/U1-RFID) — спецификации меток.
- [MIFARE Classic Tool](https://github.com/ikarus23/MifareClassicTool) и [NFC Tools](https://www.wakdev.com/) — работа с NFC.

## Лицензия

[GNU GPL v3.0](LICENSE).
