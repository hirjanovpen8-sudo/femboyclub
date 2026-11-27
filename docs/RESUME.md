# После перезагрузки: что запустить

WSL2 и VirtualMachinePlatform включены, порты на роутере и в Windows Firewall
проброшены. Осталось поставить Docker и поднять стек.

> Попытка поставить Docker Desktop **до** перезагрузки уже была и завершилась
> кодом 1: установщик требует активный WSL2. Это ожидаемо — повтори после ребута.

## Самый простой путь: один скрипт

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\finish-setup.ps1
```

Он сам: проверит WSL2 → поставит и запустит Docker → сгенерирует конфиг (если
нужно) → поднимет стек с `-Build` → прогонит проверки → создаст инвайт →
откроет сайт в браузере. Дальше можно переходить к ручным шагам, если что-то
пойдёт не так.

## 1. Docker Desktop

```powershell
winget install --id Docker.DockerDesktop -e --accept-package-agreements --accept-source-agreements
```

Затем запусти **Docker Desktop** из меню Пуск и дождись, пока в трее не
пропадёт «Starting…». Проверка:

```powershell
docker version
docker compose version
```

Если `docker` не находится — перезапусти терминал (PATH обновится).

## 2. Первый запуск стека

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\start.ps1 -Build
```

Первый запуск: ~2 ГБ образов, сборка веб-клиента 2–5 минут, потом Caddy
получит сертификат Let's Encrypt.

## 3. Проверка

```powershell
cd D:\FemboyClub\server
docker compose ps
docker compose logs --tail 50 caddy
curl.exe -I http://127.0.0.1
```

Снаружи — с телефона по мобильному интернету (не Wi-Fi):
`https://femboyclub.91-216-46-204.sslip.io`

## 4. Первый пользователь

```powershell
powershell -ExecutionPolicy Bypass -File D:\FemboyClub\scripts\create-invite.ps1
```

Открыть сайт → «Создать аккаунт» → логин, пароль, инвайт → сохранить код
восстановления.

## Если что-то сломалось

| Симптом | Команда / причина |
|---|---|
| Контейнер в `Restarting` | `docker compose logs <имя>` |
| Нет сертификата | порт 80 снаружи, `docker compose logs caddy` |
| Ошибка `pull access denied` | `docker login ghcr.io` не нужен; образы публичные |
| Мало RAM | `docker stats`, поднять лимиты в `compose.override.yml` |
| Порт занят | `netstat -ano | findstr :443` |

## Остановка

```powershell
cd D:\FemboyClub\server
docker compose down
```