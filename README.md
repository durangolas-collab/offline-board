# Offline Board

Офлайн-доска в стиле Miro для **Android** и **Windows** из одного кода на Flutter.
Работает без интернета: доски хранятся локально и переносятся между устройствами
файлами `.oboard` (обычный JSON).

## Возможности

- Бесконечный холст: панорамирование, масштабирование, сетка.
- Элементы: стикеры, фигуры (прямоугольник / эллипс / треугольник / ромб), текст,
  линии и стрелки-связи, изображения, фреймы.
- Редактирование: перемещение, ресайз, поворот через свойства, цвета, прозрачность,
  текст, размер шрифта, блокировка, видимость.
- Слои (порядок, z-order), группы/разгруппировка, дублирование.
- Комментарии с привязкой к позиции и статусом «решён/не решён».
- Undo/Redo (50 шагов), автоматическое сохранение.
- Импорт/экспорт файлов: на Windows — диалог выбора папки, на Android — «Поделиться».

## Запуск

Нужны Flutter SDK (Dart >= 3.3) и, соответственно, Android SDK / Visual Studio с
нагрузкой C++ для Windows.

```bash
cd offline_board
flutter pub get

# Если папки платформ созданы не полностью, сгенерируйте их:
flutter create --platforms=android,windows .

# Запуск
flutter run -d windows
flutter run -d <id_android_устройства>
```

> Если `flutter create` перезаписал `android/app/src/main/AndroidManifest.xml`,
> верните в него блок `<queries>` из этого репозитория — он нужен для
> «Поделиться файлом» и выбора изображений.

Сборка релиза:

```bash
flutter build windows --release
flutter build apk --release
```

## Готовая сборка APK + EXE через GitHub Actions

В репозитории есть `.github/workflows/build.yml`: два задания собирают Release APK
(Ubuntu) и Release EXE вместе с DLL (windows-latest).

1. Загрузите папку `offline_board` в новый GitHub-репозиторий (или добавьте её в существующий).
2. Откройте вкладку **Actions** → **Build APK + Windows EXE** → **Run workflow**.
3. После завершения скачайте артефакты `apk-release` и `windows-release`.

Автоматически это можно сделать с токеном GitHub (classic PAT со скоупами
`repo` и `workflow`; токен создаётся на https://github.com/settings/tokens):

```bash
export GITHUB_TOKEN=ghp_...
export GITHUB_REPO=username/offline-board
# CREATE_REPO=1  # если репозиторий ещё не существует
python3 tools/github_build.py
```

Скрипт сам запушит код, запустит workflow, дождётся сборки и скачает
артефакты в папку `artifacts/`. Внимание: push выполняется с `-f` — не
используйте скрипт с репозиторием, где есть ценные данные.
   - APK: `app-release.apk` (универсальный) и `app-{arm64-v8a,armeabi-v7a,x86_64}-release.apk`.
   - EXE: `offline-board-windows.zip` — распакуйте целиком, `.exe` работает только вместе с DLL из архива.

Workflow можно также запустить автоматически по тегу `v*`.

Локально на Windows APK/EXE собираются командами:

```bash
flutter build apk --release
flutter build windows --release
```

> Сборка Windows EXE возможна только на Windows (нужны Visual Studio и Windows SDK).
> В Linux-контейнере, где находится код, собрать `.exe` технически нельзя.

## Перенос досок между Android и Windows

1. На Android: откройте доску → кнопка экспорта → «Поделиться» → сохраните файл
   в облако, на флешку или отправьте себе по почте.
2. На Windows: на главном экране «Импорт файла» → выберите `.oboard`.
3. Обратно: на Windows кнопка экспорта сохраняет файл в выбранную папку;
   на Android импорт работает так же.

Формат — обычный JSON с полями `app`, `version`, `id`, `name`, `elements`,
`comments`, `groups`, `settings`. Изображения хранятся внутри JSON как base64,
поэтому файл полностью автономен.

Готовый файл для проверки импорта лежит в `examples/example.oboard`.

## Горячие клавиши

| Действие | Клавиши |
| --- | --- |
| Выделить всё | Ctrl+A |
| Дублировать | Ctrl+D |
| Удалить | Delete / Backspace |
| Отменить | Ctrl+Z |
| Повторить | Ctrl+Y / Ctrl+Shift+Z |
| Панорамирование | Зажать пробел или среднюю кнопку мыши |
| Масштаб | Ctrl+колесо мыши / жест щипка |
| Редактировать текст | Двойной клик по стикеру/тексту/фигуре |

## Структура

```
lib/
  main.dart, app.dart
  models/       — Board, BoardElement и его подвиды, комментарии, группы
  providers/    — BoardProvider: состояние, история, выделение, сохранение
  services/     — чтение/запись и импорт/экспорт файлов
  widgets/      — холст, элементы, панели инструментов/свойств/слоёв/комментариев
  screens/      — список досок и редактор
android/        — манифест с запросами для share/file picker
```
