# Установка FemboyClub

## Что понадобится

- Windows 10 1809+ / Windows 11, x64 (проверено на Win10 21H2, build 19044)
- Права администратора
- 4+ ГБ RAM свободных, 10 ГБ на диске (образы Docker + 30 ГБ под файлы)
- Белый статический IP и доступ к настройкам роутера
- Домен: используется бесплатный `femboyclub.91-216-46-204.sslip.io`
  (sslip.io резолвит любое имя вида `<что-угодно>.<ip-через-дефисы>.sslip.io`)

## Шаг 1. Включить WSL2 (нужна перезагрузка)

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\install-prereqs.ps1
```

Скрипт включает `Microsoft-Windows-Subsystem-Linux` и `VirtualMachinePlatform`.
**Перезагрузи ПК** — без этого WSL2 не заработает.

## Шаг 2. Docker Desktop

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\install-docker.ps1
```

Ставит Docker Desktop через winget, запускает его и ждёт готовности демона.
Если winget не сработал — поставь вручную с docker.com (личное использование бесплатно).

## Шаг 3. Конфиг и запуск

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\generate-config.ps1
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\start.ps1 -Build
```

`-Build` нужен при первом запуске и после изменений в `web/`: собирается образ
веб-клиента с брендингом, остальные образы тянутся с ghcr.io.

Первый запуск: ~2 ГБ образов + 2–5 минут сборки веб-клиента.

## Шаг 4. Порты

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\firewall.ps1
```

Затем пробрось на роутере 80/443 TCP, 7881 TCP, 50000–50100 UDP —
инструкция: [PORTS_XIAOMI.md](PORTS_XIAOMI.md) (и версия для ИИ: [FOR_AI_PORTS.md](FOR_AI_PORTS.md)).

## Шаг 5. Первый вход

1. Открой `https://femboyclub.91-216-46-204.sslip.io` — должен открыться
   boot-экран и страница входа.
2. Создай инвайт:

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\create-invite.ps1
```

3. Нажми «Создать аккаунт», введи логин, пароль и код инвайта.
4. Первый зарегистрированный аккаунт — твой; дальше раздавай инвайты.

## Шаг 6. Приложение для Windows

Собранный установщик лежит в `desktop\dist\FemboyClub-Setup-1.0.0.exe`
(портативная версия — `FemboyClub-Portable-1.0.0.exe`).

Приложение открывает тот же сервер. Чтобы указать другой адрес, положи рядом
с `.exe` файл `config.json`:

```json
{ "url": "https://femboyclub.91-216-46-204.sslip.io" }
```

или запусти с `--url=https://...`.

## Полезные команды

```powershell
cd D:\FemboyClub\server
docker compose ps                 # статус контейнеров
docker compose logs -f api        # логи API
docker compose logs -f caddy      # сертификат / прокси
docker compose restart caddy      # перезапуск прокси
docker compose down               # остановить
scripts\backup.ps1                # бэкап Mongo + вложений
```

## Если что-то не работает

| Симптом | Что проверить |
|---|---|
| Сайт не открывается снаружи | порты 80/443 на роутере, Windows Firewall, CGNAT (WAN-IP ≠ 91.216.46.204) |
| Нет сертификата | `docker compose logs caddy`, доступность порта 80 извне |
| Голос не подключается | UDP 50000–50100, 7881 TCP; с мобильного интернета |
| «File too large» | лимиты в `Revolt.toml` (`features.limits.default.file_upload_size_limit`) |
| Контейнер падает по памяти | `docker stats`, поднять `mem_limit` в `compose.override.yml` |
| Забыл пароль | пока сброс через админа: `docs/QUOTAS.md` и раздел «Админка» |

## Обновление

```powershell
cd D:\FemboyClub\server
docker compose pull
powershell -File D:\FemboyClub\scripts\start.ps1 -Build
```

Перед обновлением — `scripts\backup.ps1`.