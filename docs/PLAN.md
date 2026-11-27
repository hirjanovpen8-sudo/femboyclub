# FemboyClub — план и решения

Статус: сборка проекта. Дата старта: 2026-11-28.

## Что строим

Self-hosted аналог Discord на базе **Stoat** (бывший Revolt), форк
[stoatchat/self-hosted](https://github.com/stoatchat/self-hosted) + брендинг
`for-web`. Доступ — сайт + PWA + десктоп-приложение `.exe` (Windows 10/11 x64).

## Железо и сеть

| Параметр | Значение |
|---|---|
| ПК | Xeon E5-2650 v2, 16 потоков, 64 ГБ RAM |
| ОС | Windows 10 Pro 21H2 (build 19044), x64 |
| Диски | C: 128 ГБ свободно, D: 92 ГБ свободно |
| Публичный IP | 91.216.46.204 (статический, белый) |
| Домен | `femboyclub.91-216-46-204.sslip.io` (sslip.io, без регистрации) |
| Локальная сеть | 192.168.31.0/24, роутер Xiaomi `192.168.31.1` |
| Radmin VPN | 26.24.6.25 (резервный доступ, если домен/порты отвалятся) |

## Состав стека (Docker)

`mongo`, `valkey`, `rabbitmq`, `minio`, `caddy`, `api`, `events`, `autumn`
(file-server), `january` (proxy), `gifbox`, `crond`, `pushd`, `voice-ingress`,
`livekit`, `web`.

Итого ~15 контейнеров, целевое потребление 2–3 ГБ RAM.

## Решения

1. **Docker Desktop, не голый Docker Engine в WSL.**
   Причина: на Windows 10 без mirrored-сети порты WSL2 наружу не пробрасываются,
   а `netsh portproxy` не умеет UDP. А голосу нужен UDP 50000–50100.
   Docker Desktop пробрасывает и TCP, и UDP. Личное использование — бесплатно.
2. **Данные:**
   - MongoDB/Valkey/RabbitMQ — Docker named volumes в ext4 внутри WSL
     (bind-mount на `/mnt/d` через 9p медленный и рискованный для БД);
   - вложения (MinIO) — bind-mount на `D:\FemboyClub\data\minio` (30 ГБ);
   - бэкапы — `D:\FemboyClub\backups`.
3. **HTTPS:** Caddy + Let's Encrypt, HTTP-01 (нужен порт 80).
   Домен на sslip.io. Провайдер не должен блокировать 80/443 — проверить после запуска.
4. **Регистрация только по инвайтам:** `[api.registration] invite_only = true`,
   инвайты создаются скриптом (mongosh).
5. **Квоты на файлы:** 100 МБ на файл, 500 МБ в сутки на пользователя,
   30 ГБ всего. Реализация — патч file-server (`autumn`), см. `docs/QUOTAS.md`.
6. **Брендинг:** свои ассеты в `web/packages/client/scripts/assets_fallback`
   (whitelabel-фолбэк — официально поддерживаемый путь), правка строк,
   темы Material You (акцент — фуксия/фиолет), boot-экран с CRT/глитчем.
7. **Лицензия:** все компоненты AGPL-3.0 → форк публикуем на GitHub
   (требование AGPL при сетевом использовании).

## Порты (проброс на роутере)

| Порт | Протокол | Назначение |
|---|---|---|
| 80 | TCP | HTTP → редирект на HTTPS + ACME HTTP-01 |
| 443 | TCP | сайт, API, WebSocket, /autumn, /livekit |
| 7881 | TCP | LiveKit WebRTC (TCP fallback) |
| 50000–50100 | UDP | LiveKit медиа (голос/видео) |

Плюс правила Windows Firewall для этих портов.

## Порядок запуска

1. Включить `Microsoft-Windows-Subsystem-Linux` + `VirtualMachinePlatform`.
2. Установить Docker Desktop (winget).
3. **Перезагрузка** (без неё WSL2 не заработает).
4. Запустить `scripts\start.ps1` — поднимет стек.
5. Пробросить порты на роутере (пароль вводит владелец сам).
6. Проверить `https://femboyclub.91-216-46-204.sslip.io`.
7. Создать инвайт и первого пользователя-админа.

## Безопасность

- Пароль администратора роутера дважды попал в чат → **сменить**.
- Секреты стека (JWT, VAPID, S3-ключи) — в `server/secrets.env`, не в git.
- `.gitignore` закрывает `secrets.env`, `data/`, `backups/`.
- Публичный доступ: только приглашённые; при желании — закрыть за Radmin VPN.

## Открытые вопросы

- Провиder не блокирует 80/443? (проверить после первого запуска)
- Нужна ли почта для сброса пароля (SMTP) — пока нет, сброс делает админ.
- Видео/демонстрация экрана — доступны в LiveKit, но требования к каналу выше.