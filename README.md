# FemboyClub

Свой Discord для своих: серверы, каналы, роли, личные сообщения, файлы и голос —
на вашем железе, без подписок и без лимитов Discord.

Построено на **Stoat** (бывший Revolt): форк self-hosted-стека и веб-клиента
с брендингом FemboyClub.

## Что внутри

| Путь | Что это |
|---|---|
| `docs/` | инструкции: установка, порты, квоты, аккаунты, статус проекта |
| `scripts/` | установка WSL2/Docker, генерация конфига, запуск, инвайты, бэкапы, звуки, иконки |
| `config/server/` | шаблоны конфигов стека (TOML, compose overlay, Caddyfile) |
| `quota-proxy/` | сервис квоты 500 МБ/день на пользователя |
| `desktop/` | Electron-приложение для Windows 10/11 |
| `branding/` | логотип, wordmark, иконки, boot-экран, 15 звуков |

Веб-клиент и бэкенд живут отдельными форками (код с изменениями):

- [femboyclub](https://github.com/hirjanovpen8-sudo/femboyclub) — этот репозиторий (доки, скрипты, брендинг, десктоп)
- [self-hosted](https://github.com/hirjanovpen8-sudo/self-hosted) — стек Docker, конфиг, Caddy, квоты
- [for-web](https://github.com/hirjanovpen8-sudo/for-web) — клиент с брендингом и аккаунтами
- [stoatchat](https://github.com/hirjanovpen8-sudo/stoatchat) — бэкенд с recovery-кодами

## Возможности

- Discord-подобный UI: серверы, каналы, категории, роли, права, DM, треды.
- Голос и видео через LiveKit (порты 7881/tcp, 50000–50100/udp).
- Только по инвайтам (`invite_only = true`), до 20 человек.
- Аккаунты: **логин + пароль**, при регистрации выдаётся уникальный
  код восстановления — почта не нужна. Код хранится как SHA-256.
- Лимиты файлов: 100 МБ на файл, 500 МБ/день на пользователя, 30 ГБ всего.
- Брендинг: розово-фиолетовая тема Material You, boot-экран с CRT/глитчем,
  RU по умолчанию, свои звуки.
- Доступ: сайт, PWA и `.exe` для Windows 10/11.

## Быстрый старт

```powershell
# 1. Включить WSL2 (нужна перезагрузка)
powershell -ExecutionPolicy Bypass -File scripts\install-prereqs.ps1

# 2. После перезагрузки
powershell -ExecutionPolicy Bypass -File scripts\install-docker.ps1
powershell -ExecutionPolicy Bypass -File scripts\start.ps1 -Build

# 3. Инвайт для первого пользователя
powershell -ExecutionPolicy Bypass -File scripts\create-invite.ps1
```

Подробно: [docs/SETUP.md](docs/SETUP.md), [docs/RESUME.md](docs/RESUME.md).

## Документация

- [Установка](docs/SETUP.md)
- [Проброс портов на Xiaomi](docs/PORTS_XIAOMI.md) и [задание для ИИ](docs/FOR_AI_PORTS.md)
- [Квоты](docs/QUOTAS.md)
- [Аккаунты и коды восстановления](docs/ACCOUNTS.md)
- [Админка: инвайты, роли, модерация, бэкапы](docs/ADMIN.md)
- [Текущий статус](docs/STATUS.md)

## Лицензия

Код основан на Stoat и распространяется под **AGPL-3.0** (см. LICENSE в форках
`self-hosted`, `for-web`, `stoatchat`). Исходники форков публичны — это
требование AGPL при сетевом использовании.