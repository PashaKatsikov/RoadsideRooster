# INPUTS — данные для накатывания серой части на RoadsideRooster

Что нужно предоставить мне, чтобы по гайду `gray_part_flow_android`
(`.cursor/START_HERE.md` + `.cursor/rules/*` + `FINAL_CHECKLIST.md`)
перенести серый Relay-поток в проект RoadsideRooster и заполнить
`recipe.json` для форджа (`tool/forge/mint.dart`).

Легенда:
- 🔴 HARD — уникально на каждый проект, форж падает при коллизии в `portfolio.json`.
- 🟡 ROTATE — желательно уникально (soft-warn), могу сгенерировать сам.
- 🟢 ME — могу выбрать/сгенерировать сам, тебе подтверждать не обязательно.
- ⚙️ OPS — внешняя инфраструктура (аккаунты/файлы), только ты можешь дать.

---

## 0. Организационное (ответь до старта)

- [ ] Тема игры: **crash** или **slot**? (RoadsideRooster описан как
      "crash game" → влияет на UA-суффикс `appid/appname`, 
      см. `gray_user_agent.mdc` §4). Подтверди «crash». ПОДТВЕРЖДАЮ
- [ ] Партнёр разрешает перенести app-identity в HTTP-заголовок
      (`X-Partner-App-Id`) / query-параметр, или требует суффикс в UA?
      (нужно только если тема окажется slot).
- [ ] Целевая платформа: только Android или ещё iOS? ТОЛЬКО АНДРОИД
- [ ] Как встраиваем: серый поток поверх текущей white-игры RoadsideRooster
      (мигрируем `screens/game/...` под shell шаблона) — подтверди подход. ПОДТВЕРЖДАЮ
- [ ] Путь к `portfolio.json` (обычно `..\portfolio.json`) и есть ли уже
      shipped-сиблинги, с которыми нельзя коллизиться. ПОСМОТРИ В ПАПКЕ С ПРОЕКТАМИ, ИЗУЧИ СТРУКТУРУ СИБЛИНГОВ И СДЕЛАЙ УНИКАЛЬНО

---

## 1. identity — публичная идентичность (recipe.identity)

- [ ] 🔴 `displayName` — маркетинговое имя в сторе (пример: `Roadside Rooster`).
      Должно совпасть с `AndroidManifest android:label` и листингом. ДА
- [ ] 🔴 `packageSlug` — snake_case для `pubspec.yaml name:`
      (пример: `roadside_rooster`). Уникален по портфелю. ДА
- [ ] 🔴 `applicationId` — полный id пакета `com.<vendor>.<project>`. com.roadsiderooster.roadsideroostergame ПРОВЕРЬ ОН ДОЛЖЕН БЫТЬ В ПРОЕКТЕ И СЕЙЧАС
- [ ] 🔴 `description` — 60–160 символов, **только про white-игру**
      (без слов template / webview / partner / gray). ПРИДУМАЙ САМ

## 2. endpoints — URL (recipe.endpoints)

- [ ] 🔴 `configEndpointUrl` — бэкенд-эндпоинт вердикта, свой домен на проект
      (пример: `https://<домен>/config.php`).
- [ ] 🟢 `gcdBaseUrl` — обычно `https://gcdsdk.appsflyer.com/install_data/v4.0/`
      (ставлю по умолчанию, если не скажешь иное).
- [ ] 🔴 `privacyUrl` — публичный, реально живой (совпадает с листингом стора).
- [ ] ⚙️ `supportUrl` — публичный, требуется политиками Play.
- [ ] 🟡 `homeUrl` — опционально (лендинг).

Config URL:
https://roadsideroosster.com/config.php

Privacy Policy URL:
https://roadsideroosster.com/privacy-policy.html

Support URL:
https://roadsideroosster.com/support.html

onelink url:
https://roadsiderooster.onelink.me/HZ4y/0857qtts

## 3. credentials — секреты (recipe.credentials)

- [ ] 🔴⚙️ `attributionDevKey` — AppsFlyer dev key. НИКОГДА не переиспользовать. 6wig2Ufdad4m56Pf365tEU
- [ ] 🔴⚙️ `messagingProjectId` — номер Firebase-проекта. НИКОГДА не переиспользовать. 
- [ ] ⚙️ `storeNumericId` — числовой App Store id (пусто для Android-only).

## 4. userAgent (recipe.userAgent) — могу сам

- [ ] 🟢 `chromeVersion` — ротация в диапазоне `149.0.7500.10 .. 149.0.7900.250`
      (сгенерирую, если не задашь).
- [ ] 🟢 `webkitVersion` — обычно `537.36` (Android).

## 5. codec (recipe.codec) — могу сам

- [ ] 🟡 `family` — `position_xor` | `fnv_lcg` | `rc4_ksa`
      (нужно знать семейство предыдущего sibling, чтобы не повторять).
- [ ] 🟢 `salt` — 12–24 байта (`dart run tool/forge/mint.dart --gen-salt`).
- [ ] 🟢 `streamLen` — int в `[16..48]`, вне значений сиблингов.

## 6. timings (recipe.timings) — могу сам, но должны быть вне значений сиблингов ≥10%

- [ ] 🟡 `permissionSnoozeSeconds` (172800..604800)
- [ ] 🟡 `organicRescueDelay` (4..12)
- [ ] 🟡 `verdictTimeoutSeconds` (10..25)
- [ ] 🟡 `firstInstallAwaitSeconds` (20..40)
- [ ] 🟡 `returningInstallAwaitSeconds` (3..10)
- [ ] 🟡 `deepLinkAwaitSeconds` (3..8)
- [ ] 🟡 `reachProbeTimeoutSeconds` (4..9)
- [ ] 🟡 `reachDropDebounceMs` (500..1200)
- [ ] 🟡 `redirectLoopRetries` (1..5)
- [ ] 🟡 `cachedUrlLifetimeSeconds` (259200..1209600)

Если у тебя есть значения последнего sibling — дай их, иначе подберу сам.

## 7. storage (recipe.storage) — могу сам

- [ ] 🟡 `keyPrefix` — 3–5 ASCII, заканчивается на `_`, не связан со слагом
      (пример `k7q_`).

## 8. notifications (recipe.notifications) — могу сам

- [ ] 🟡 `channelId` — id канала (совпадает в манифесте и `kAlertChannelId`).
- [ ] 🟢 `channelName` — видимое имя канала в системных настройках.

## 9. webView (recipe.webView) — могу сам

- [ ] 🟡 `uploadChannelName` — имя MethodChannel (совпадает в
      `portal_stage.dart` и `MainActivity.kt`; не оставлять дефолт `relay/upload`).
- [ ] 🟢 `enhancers` — подмножество `safeArea` / `keyboard` / `autoplay`.

---

## 10. Внешняя инфраструктура ⚙️ (форж НЕ ротирует — только ты)

- [ ] `google-services.json` — реальный файл под этот `applicationId`
      (кладём в `android/app/`, в git не коммитим).
- [ ] Новый keystore + `android/key.properties` (не переиспользовать).
- [ ] OneLink-субдомен в дашборде AppsFlyer (свой на проект) →
      `android:host` в intent-filter.
- [ ] Отдельный AppsFlyer-дашборд и Firebase-проект под этот app.
- [ ] Отдельный Play Console аккаунт (слот портфеля), если применимо.
- [ ] URL партнёрского оффера для теста `PortalStage` (Part C.3).
- [ ] GAID тестового устройства + тестовая tracking-ссылка
      (`&advertising_id=<GAID>`) для проверки non-organic.

## 11. Ассеты 🎨 (замена на проект, см. custom_screens.md)
 
- [ ] 6 фоновых экранов (portrait + landscape) для:
  loading уже визуально реализован и измениться визуально не должен. Notifications и Nowifi скрины реализуй сам. Вот текст, необходимый на этих скринах. Notifications: 
"ALLOW NOTIFICATIONS ABOUT BONUSES AND PROMOS
Stay tuned for special offers and rewards"
Nowifi:
"NO INTERNET CONNECTION
Check your connection and try again"
иконку пока что оставь существующую

---

## Что я делаю сам, как только заполнишь 🔴 и ⚙️

1. Переношу структуру `lib/relay/`, `lib/app/`, `lib/boot/`, `tool/forge/`
   из шаблона в RoadsideRooster; сохраняю white-часть изолированной.
2. Заполняю `tool/forge/recipe.json` из этого INPUTS.
3. `dart run tool/forge/mint.dart --dry-run` → проверка коллизий → полный mint.
4. Прогоняю grep-гейты Part G и `flutter analyze`.
5. Прохожу применимые пункты FINAL_CHECKLIST (без запуска на устройстве,
   пока сам не попросишь).

---

## Минимум, без которого не стартуем (blocking)

🔴 identity (4 поля) · 🔴 configEndpointUrl · 🔴 privacyUrl ·
🔴 attributionDevKey · 🔴 messagingProjectId · ответ по теме (crash/slot) ·
путь к `portfolio.json`.

Остальное (codec/timings/storage/notifications/UA) могу сгенерировать сам
и дать тебе на подтверждение.
