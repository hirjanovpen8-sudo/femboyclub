# Статус проекта FemboyClub

Обновлено: 2026-11-28, перед первой перезагрузкой.

## Готово и проверено

| Блок | Артефакт | Проверка |
|---|---|---|
| Веб-клиент | `web/packages/client/dist` | `vite build` — успешно, 2 раза |
| Брендинг | `branding/logo.svg`, `wordmark.svg`, `icon.ico`, PNG 192/512/maskable | сгенерировано headless Chrome, ICO собран |
| Boot-экран | `web/.../index.html` | входит в `dist/index.html` (CRT/глитч, FEMBOYCLUB) |
| Звуки | 15 `.ogg` в `branding/sounds` + `assets_fallback/sounds` | загружены в `dist/assets` |
| Десктоп | `desktop/dist/FemboyClub-Setup-1.0.0.exe` (78 МБ) | electron-builder, exit 0 |
| Конфиг сервера | `server/Revolt.toml` | `tomllib` — OK, invite_only, 100 МБ, body 130 МБ |
| LiveKit | `server/livekit.yml` | 7881/tcp, 50000–50100/udp |
| Квоты | `quota-proxy/quota-proxy.js` (152 строки) | `node --check` OK; функциональный тест `test-quota.mjs` — 5/5 (600 Б ок, вторая 600 Б → 413, остаток 300 Б ок, счётчик 900) |
| Прокси-маршрут | `server/Caddyfile` → `quota:14707` | проверено по файлу; `caddy validate` → **Valid configuration** |
| Скрипты | 11 `.ps1` | UTF-8 BOM, все парсятся PowerShell 5.1 |
| Аккаунты | поля/эндпоинты/UI по коду | требует сборки бэкенда (см. ниже) |
| Lighthouse | — | не запускался |

## Требует перезагрузки и Docker

1. Docker Desktop ещё не работает (WSL2 только после ребута).
2. Бэкенд с патчем аккаунтов (`delta`, `revolt-database`) **не компилировался** —
   в Dockerfile стека по умолчанию берутся готовые образы `ghcr.io/stoatchat/api`.
   Чтобы включить recovery-коды, нужно собрать образ `api` из `backend/`:

   ```powershell
   cd D:\FemboyClub\backend
   docker build -t femboyclub/api:local .
   # затем в compose.override.yml:
   # api:
   #   image: femboyclub/api:local
   ```

   До этой сборки регистрация работает по e-mail (страница регистрации уже
   просит логин, но сервер вернёт 400 на синтетический адрес? — нет, .local
   принимается; просто код восстановления не будет сгенерирован, клиент
   покажет старый путь входа). Проверить после первого запуска.
3. Сертификат Let's Encrypt появится только после запуска Caddy.
4. Голос — проверить с телефона по мобильному интернету.

## Публикация (сделано)

| Репозиторий | Ссылка |
|---|---|
| Umbrella (доки, скрипты, брендинг, десктоп) | https://github.com/hirjanovpen8-sudo/femboyclub |
| Стек Docker + конфиг + Caddy + квоты | https://github.com/hirjanovpen8-sudo/self-hosted |
| Веб-клиент с брендингом и аккаунтами | https://github.com/hirjanovpen8-sudo/for-web |
| Бэкенд с recovery-кодами | https://github.com/hirjanovpen8-sudo/stoatchat |

Секреты (`secrets.env`, `Revolt.toml`, `.env*`) в репозитории не попадают —
проверено через `git ls-files`.

## Следующие шаги (по порядку)

1. Перезагрузка.
2. `scripts\start.ps1 -Build` — поднять стек.
3. `docker compose ps`, `docker compose logs caddy`.
4. Открыть сайт, создать инвайт, зарегистрироваться, проверить код восстановления.
5. Собрать образ `api` (см. выше) и перезапустить.
6. Проверить голос/видео, лимиты 100 МБ/500 МБ/30 ГБ.
7. Опубликовать форки: `self-hosted`, `for-web`, `stoatchat` (backend) + umbrella-репозиторий.

## Известные ограничения

- Клиент поддерживает только веб/PWA и наш `.exe`; официальные мобильные
  приложения Stoat к self-hosted не подключаются.
- Восстановление пароля — только по коду; потерян код → админ перевыпускает
  (`scripts/recovery-code.ps1`).
- Кастомные темы (полноценный CSS-редактор) в этой версии for-web отсутствуют;
  кастомизация — акцент Material You, шрифты, радиусы, blur, размеры.
- `.exe` не подписан → SmartScreen предупредит при первом запуске.