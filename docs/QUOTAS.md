# Квоты на файлы

| Ограничение | Значение | Где реализовано |
|---|---|---|
| Размер одного файла | 100 МБ (104 857 600 Б) | `Revolt.toml` → `file_upload_size_limit.attachments` |
| Загрузка на пользователя в сутки | 500 МБ (524 288 000 Б) | сервис `quota` (Node-прокси перед file-server) |
| Общий объём вложений | 30 ГБ | квота бакета MinIO (`mc quota set`) |

## 1. Лимит на файл

`autumn` берёт лимит по тегу загрузки из `user.limits().file_upload_size_limit`.
В `server/femboyclub.toml`:

```toml
[features.limits.default.file_upload_size_limit]
attachments = 104_857_600
```

Плюс `body_limit_size = 130_000_000`, иначе axum отклонит тело запроса до
проверки лимита.

## 2. Общая квота 30 ГБ

`scripts/start.ps1` после поднятия стека выполняет:

```bash
mc quota set m/revolt-uploads --size 30GB
```

Вручную:

```powershell
docker compose run --rm --entrypoint sh createbuckets -c `
  "mc alias set m http://minio:9000 minioautumn minioautumn && mc quota set m/revolt-uploads --size 30GB"
```

При достижении лимита MinIO отвечает 403, клиент показывает ошибку загрузки.

## 3. Суточный лимит 500 МБ на пользователя

Отдельный сервис `quota` ([quota-proxy/quota-proxy.js](../quota-proxy/quota-proxy.js))
стоит между Caddy и `autumn`:

```
браузер → Caddy /autumn/* → quota:14707 → autumn:14704 → MinIO
```

- считает только `POST`-загрузки, размер берёт из `Content-Length` целиком
  (multipart-обвязка <1 КБ, перебор идёт в безопасную сторону);
- определяет пользователя по `Authorization` через `/users/@me` (кэш 10 минут);
- счётчик на день: `data/quota/quota-state.json`, ключ — UTC-дата;
- при превышении отвечает `413 {"type":"FileTooLarge"}`;
- после успешной загрузки (200) добавляет размер к счётчику.

Ограничение — по фактическому размеру запроса; если клиент загрузил файл,
а обработка упала, байты всё равно учтены. Для 20 человек этого достаточно.

## Администрирование

```powershell
# посмотреть счётчик
Get-Content D:\FemboyClub\server\data\quota\quota-state.json

# сбросить дневной лимит конкретному пользователю:
# остановить quota, поправить json, запустить
docker compose stop quota
notepad D:\FemboyClub\server\data\quota\quota-state.json
docker compose start quota
```

Полный сброс: удалить файл и перезапустить сервис — счётчики начнутся с нуля.

## Почему не патч Rust

Патч `crates/services/autumn` потребовал бы пересборки Rust-образа (десятки
минут, плюс риск). Прокси не трогает upstream-код, обновляется отдельно и
проверяется `node --check`. Если позже понадобится жёсткая атомарность
(например, несколько инстансов), логику можно перенести в Redis.