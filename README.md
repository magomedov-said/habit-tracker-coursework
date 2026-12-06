# Habit Tracker

Минимальный однопользовательский сервис для курсовой работы: создание привычек, список, изменение названия, отметка выполнения и история. Java, Spring Boot, REST/JSON и файловая H2. Интерфейс — HTTP-запросы из PowerShell; отдельного графического интерфейса нет.

## Границы задания

Сокращённый вариант отличается от ранее обсуждавшегося плана: PostgreSQL заменена на H2, исключены пользователи, Spring Security, JWT, отдельная статистика и JUnit. Эти изменения необходимо согласовать с преподавателем для подтверждения пункта 2.1 критериев. Проект не предоставляет аутентификацию и разграничение доступа. По умолчанию он принимает соединения только с локального компьютера: `127.0.0.1:8080`.

## Требования и версии

- Java 17 или новее в пределах совместимости Spring Boot 4.1.3. Фактическая сборка и проверка выполнены на Temurin Java 25.0.4.1; отдельно на Java 17 приложение не запускалось.
- Apache Maven 3.6.3 или новее; проверено на Maven 3.9.16.
- Spring Boot 4.1.3; Java-код компилируется с `--release 17`.
- H2 и остальные зависимости получают версии из Spring Boot Dependency Management, без ручного смешивания версий.
- Для первой сборки требуется доступ к Maven Central. Для запуска готового JAR Maven и сеть не нужны.

## Сборка и запуск

Откройте PowerShell в каталоге `habit-tracker`:

```powershell
java --version
mvn --version
mvn package
java -jar .\target\habit-tracker-1.0.0.jar
```

Остановить сервер можно сочетанием Ctrl+C. При запуске из корня проекта база создаётся в `data/habit-tracker.mv.db`. Параметр H2 `WRITE_DELAY=0` отключает отложенную запись подтверждённых транзакций: проверка перезапуска не зависит от ожидания фонового сброса буфера. Каталог `data` не включён в Git. Всегда запускайте JAR из одного рабочего каталога: относительный путь базы считается от текущего каталога, а не от места хранения JAR.

Если порт занят, задайте другой:

```powershell
java -jar .\target\habit-tracker-1.0.0.jar --server.port=8081
```

В среде подготовки использовалась отдельная папка Maven, чтобы зависимости оставались внутри проекта. Для повторной сборки с уже скачанными библиотеками здесь доступна команда:

```powershell
mvn -o '-Dmaven.repo.local=.maven-repository' package
```

Папка `.maven-repository` — локальный кэш среды подготовки, в Git и сдаваемый архив она не включается. На другом компьютере используйте обычную `mvn package`.

## REST API

Названия содержат от 1 до 200 символов, не могут состоять из пробелов. Пробелы по краям удаляются перед сохранением. Ограничение длины проверяется до удаления пробелов. Одинаковые названия разных привычек разрешены; привычка определяется идентификатором.

| Метод и путь | Данные запроса | Успех |
|---|---|---|
| `POST /api/habits` | JSON `{"name":"Читать книгу"}` | `201`, JSON `{id,name}` |
| `GET /api/habits` | — | `200`, массив привычек по возрастанию id |
| `PUT /api/habits/{id}` | JSON `{"name":"Читать 20 минут"}` | `200`, JSON `{id,name}` |
| `PUT /api/habits/{id}/completions/{date}` | Тело не требуется | `201` для новой отметки; `200` для повторной |
| `GET /api/habits/{id}/completions` | — | `200`, массив дат по возрастанию |

Дата задаётся в формате `ГГГГ-ММ-ДД`, например `2026-12-04`. Произвольные корректные календарные даты, включая будущие, разрешены: дополнительных правил о допустимом периоде в сокращённом задании нет.

Пример ответа истории: `["2026-12-03","2026-12-04"]`. Новая привычка имеет пустую историю `[]`. Удаление привычек и отметок не реализовано, поскольку отсутствует в пяти согласуемых сценариях минимального варианта.

### Примеры PowerShell

Во втором окне PowerShell после запуска сервера:

```powershell
$baseUrl = 'http://127.0.0.1:8080/api/habits'
$json = @{ name = 'Читать книгу' } | ConvertTo-Json
$habit = Invoke-RestMethod -Uri $baseUrl -Method Post `
    -ContentType 'application/json; charset=utf-8' `
    -Body ([System.Text.Encoding]::UTF8.GetBytes($json))
$habit
Invoke-RestMethod -Uri $baseUrl -Method Get

$json = @{ name = 'Читать 20 минут' } | ConvertTo-Json
Invoke-RestMethod -Uri "$baseUrl/$($habit.id)" -Method Put `
    -ContentType 'application/json; charset=utf-8' `
    -Body ([System.Text.Encoding]::UTF8.GetBytes($json))

Invoke-WebRequest -UseBasicParsing -Uri "$baseUrl/$($habit.id)/completions/2026-12-04" -Method Put
Invoke-RestMethod -Uri "$baseUrl/$($habit.id)/completions" -Method Get
```

`Invoke-WebRequest` показывает HTTP-статус. Успешная отметка выполнения не содержит тела ответа.

### Ошибки

Основные ошибки API возвращаются в JSON: `{"status":400,"message":"Название привычки не должно быть пустым"}`.

- `400` — пустое/отсутствующее/слишком длинное название, повреждённый JSON, неверный идентификатор или дата.
- `404` — привычка с указанным идентификатором отсутствует.
- `409` — конфликт целостности при записи. Два одновременных запроса на одну дату могут столкнуться с уникальным ограничением; данные не дублируются. Обычный последовательный повтор возвращает `200`.
- `500` — непредвиденная серверная ошибка; внутренние сведения пользователю не раскрываются, причина записывается стандартным журналом Spring Boot в консоль.

## Проверка готового JAR

Сценарии ручного HTTP-протокола воспроизводятся скриптом `verify.ps1`. Он запускает именно готовый JAR, отправляет запросы, останавливает процесс, запускает JAR повторно и проверяет сохранность названия и истории. JUnit и интеграционный тестовый фреймворк в проект не добавлены.

```powershell
powershell -NoProfile -File .\verify.ps1
```

Если порт 18181 занят:

```powershell
powershell -NoProfile -File .\verify.ps1 -Port 18182
```

Скрипт каждый раз создаёт отдельную базу в `verification/runs/<идентификатор>/`. Рабочий каталог `data` не изменяется. Журналы двух запусков и подробный JSON находятся в каталоге запуска. Последний результат дублируется в `verification-results.json` и в читаемой таблице `verification-results.md`. Это проверка основных сценариев, а не доказательство отсутствия всех возможных ошибок или нагрузочной устойчивости.

## Структура

```text
src/main/java/ru/habittracker/
  HabitTrackerApplication.java
  api/          HTTP-контроллер, структуры запросов/ответов, обработка ошибок
  model/        Habit и Completion
  repository/   Spring Data JPA-репозитории
  service/      Бизнес-операции и ошибка отсутствующей привычки
src/main/resources/application.properties
pom.xml
verify.ps1
```

`HabitService` выполняет операции в транзакциях. H2 хранит таблицы `habits` и `completions`. Внешний ключ связывает отметку с привычкой; уникальное ограничение `(habit_id, completed_on)` защищает от дубликатов. В API возвращаются простые данные, а не JPA-связи.

## GitHub

Исходный код опубликован: [magomedov-said/habit-tracker-coursework](https://github.com/magomedov-said/habit-tracker-coursework).

Отчёт в DOCX и PDF, соответствие требованиям и пояснения для защиты передаются автору отдельным комплектом. Для запуска используйте готовый JAR из [версии v1.0.0](https://github.com/magomedov-said/habit-tracker-coursework/releases/tag/v1.0.0) либо соберите проект командой `mvn package`.

Проверка 06.12.2026: Maven `BUILD SUCCESS`, 18 из 18 HTTP-проверок пройдены, выполнены два запуска готового JAR и проверено сохранение названия и истории после перезапуска. Фактический протокол — `verification-results.json`, читаемая таблица — `verification-results.md`, журнал сборки — `build.log`.

## Источники и использование материалов

Исходный прикладной код подготовлен с помощью ИИ (Codex) для этой курсовой. Код из проекта-примера в шаблоне не использован. При подготовке решений использована официальная документация; основные источники отчёта повторно проверены 06.12.2026:

- Spring. [Spring Boot 4.1.3 available now](https://spring.io/blog/2026/11/20/spring-boot-4-1-3-available-now/).
- Spring. [Spring Boot 4.1: System Requirements](https://docs.spring.io/spring-boot/4.1/system-requirements.html).
- Spring. [Servlet Web Applications](https://docs.spring.io/spring-boot/4.1/reference/web/servlet.html).
- Spring. [Spring Data JPA Reference](https://docs.spring.io/spring-data/jpa/reference/).
- H2. [Features: Database URL Overview](https://h2database.com/html/features.html#database_url).
- Apache Software Foundation. [Maven: Introduction to the Build Lifecycle](https://maven.apache.org/guides/introduction/introduction-to-the-lifecycle.html).

Проект не содержит специально добавленных JavaFX, Log4j, Spring Security, JWT, PostgreSQL, JUnit или генератора JavaDoc. Стандартное консольное логирование Spring Boot остаётся частью платформы; это не реализация дополнительного пункта про Log4j в консоль и файл.
