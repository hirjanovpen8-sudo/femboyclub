# Админка FemboyClub: что где делать

Отдельной панели администратора в Stoat нет: всё делается через клиент
(роли и права) и несколькими скриптами для сервера.

## Инвайты

Регистрация закрыта (`invite_only = true`). Создать код:

```powershell
powershell -File D:\FemboyClub\scripts\create-invite.ps1            # один код
powershell -File D:\FemboyClub\scripts\create-invite.ps1 -Count 5   # пять
powershell -File D:\FemboyClub\scripts\create-invite.ps1 -Code "vip2026"
```

Ссылка для друга: `https://femboyclub.91-216-46-204.sslip.io/invite/<код>`
Код одноразовый: после регистрации помечается использованным.

Отозвать все неиспользованные коды:

```powershell
cd D:\FemboyClub\server
docker compose exec -T database mongosh revolt --quiet --eval "db.account_invites.deleteMany({used:false})"
```

## Роли и права

В клиенте: сервер → «Настройки сервера» → «Роли». Права Discord-подобные:
администратор, управление каналами/ролями, бан/кик, управление сообщениями,
голос (mute/deafen/move), ники, эмодзи. Владелец сервера — тот, кто его создал.

Быстрые правила:
- `@everyone` — только чтение и голос;
- «Модератор» — Manage Messages, Kick, Ban, Timeout;
- «Админ» — Administrator (осторожно: обходит все проверки).

## Модерация

- Бан/кик — правый клик по пользователю.
- Тайм-аут — «Настройки пользователя» → Timeout (если включено в правах).
- Удаление сообщений — правый клик → Delete, либо Manage Messages.
- Жалобы (`safety/report`) складываются в БД, отдельного веб-интерфейса нет.

## Аккаунты и пароли

- Аккаунт = логин + пароль; почты нет.
- Код восстановления выдаётся один раз при регистрации.
- Потерян код → выдать новый:

```powershell
powershell -File D:\FemboyClub\scripts\recovery-code.ps1 -Username "anya"
```

Пользователь вводит его на странице «Забыл пароль?» вместе с новым паролем.

Последние входы и активные сессии видны пользователю в настройках; админ может
удалить сессии из Mongo:

```powershell
docker compose exec -T database mongosh revolt --quiet --eval `
  "db.sessions.deleteMany({user_id:'<ID>'})"
```

## Лимиты файлов

| Что | Где менять |
|---|---|
| 100 МБ на файл | `server/femboyclub.toml` → `file_upload_size_limit` |
| 500 МБ/день | `server/data/quota/quota-state.json` (счётчики), лимит — env `DAILY_LIMIT` в `compose.override.yml` |
| 30 ГБ всего | `mc quota set m/revolt-uploads --size 30GB` |

Сбросить дневной счётчик пользователю: остановить `quota`, поправить JSON,
запустить (см. [QUOTAS.md](QUOTAS.md)).

## Бэкапы

```powershell
powershell -File D:\FemboyClub\scripts\backup.ps1          # сейчас
powershell -File D:\FemboyClub\scripts\install-backup-task.ps1  # ежедневно в 04:00
```

Бэкап = дамп Mongo (gzip) + копия `data/minio`. Хранится в `D:\FemboyClub\backups`,
по умолчанию 14 дней. Проверь, что места хватает: вложения растут до 30 ГБ.

## Мониторинг и логи

```powershell
cd D:\FemboyClub\server
docker compose ps
docker compose logs -f api
docker compose logs --tail 100 caddy
docker stats --no-stream
```

## Обновление

1. `scripts\backup.ps1`
2. `docker compose pull`
3. `scripts\start.ps1 -Build`
4. `scripts\verify.ps1`

Форки обновляются слиянием upstream:

```powershell
cd D:\FemboyClub\web     # или server, backend
git fetch upstream
git merge upstream/main
# разрешить конфликты в наших файлах (index.html, Theme.ts, FlowCreate.tsx и т.п.)
```

## Опасные вещи

- Не открывать наружу 27017 (Mongo), 6379 (Valkey), 5672/15672 (RabbitMQ),
  9000 (MinIO), 14702–14707 (внутренние сервисы), 7880 (LiveKit HTTP).
- Не включать DMZ на ПК.
- `secrets.env` и `Revolt.toml` не коммитить и не пересылать в чатах.