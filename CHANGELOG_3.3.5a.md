# 3.3.5a-port1 — порт Easy-AH fix5 (1.12.1) на WoW 3.3.5a

Основа: `talex00/Easy-AH`, коммит `bb6212c` (fix5 + исправление UTF-8 имён длиннее 63 байт).

## Общее

- `EasyAH.toc`: `## Interface: 30300`, версия `3.3.5a-port1`; удалены `OptionalDeps: ShaguTweaks` и `data\vendor_prices.lua` (ванильная база цен вендора, 184 КБ).
- Lua 5.0 → 5.1 во всех 47 файлах: `this`/`arg`/`arg1…` → параметры обработчиков `self, ...`; `for k, v in t do` → `pairs(t)` (92 места); `table.setn`/`getn`-зависимости; `string.gfind` → `gmatch`; `T.vararg` → нативные `...`; `mod` → `math.fmod` где нужно.
- `libs/package.lua`: закрытый реестр модулей. Глобально публикуется только `EasyAH_module`; глобальные `module`/`require` (конфликт с другими аддонами) убраны. `localization.lua` — тоже модуль.
- `libs/T.lua`: переписан под Lua 5.1 (varargs, `select('#')`, пулы таблиц).
- `EasyAH.lua`: имя аддона из `...`; загрузка по `ADDON_LOADED` (запасной путь — `PLAYER_LOGIN`), `VARIABLES_LOADED` не используется; если `Blizzard_AuctionUI` уже загружен — интеграция при входе; интеграция выполняется один раз; ключ данных `GetRealmName()|UnitFactionGroup`.
- Окно Blizzard: заменяется только `AuctionFrame_Show` (а не глобальный `ShowUIPanel`, что портило весь UI taint'ом); `OnHide` не вызывает `CloseAuctionHouse`, когда окно Blizzard прячется под EasyAH; обработчик событий скрытой вкладки Auctions Blizzard не перерисовывает её; `SetAuctionsTabShowing`.
- `util.lua`: `M.select` с семантикой оригинала (явный nil) + поддержка `'#'` и отрицательных индексов; `hook` через `hooksecurefunc`.
- `control.lua`: события передают аргументы (`cb(kill, ...)`).

## Аукцион

- `core/post.lua`: длительности `DURATION_12/24/48 = 1/2/3`; `StartAuction(bid, buyout, runTime, stackSize, 1)` с ценами за стак; `CalculateAuctionDeposit(runTime, stackSize)`; `deposit_estimate` — 15% (нейтральный — 75%) цены вендора за 12 ч, минимум 1s.
- `core/migration.lua`: старые длительности 120/480/1440 мин → 12/24/48 ч.
- `core/scan.lua`: `page_size` — списки `owner`/`bidder` в 3.3.5a выдаются целиком (без лимита 50 на страницу), `last_page = 0`.
- `util/info.lua`: `GetAuctionItemInfo` 13 значений (`saleStatus`); для проданных лотов `duration = 0`, `delivery_time` в секундах; поля `type`/`subtype` записей заполнены (были nil); `auction_sell_item` (9 значений).
- `gui/auction_listing.lua`: строки TIME_LEFT 3.3.5a, «Sold» для проданных; исправлена сортировка по ставке; Shift+щелчок — `ChatEdit_InsertLink`; щелчки по иконке передаются строке.
- `tabs/auctions/core.lua`: отмена недоступна для проданных лотов и при `not CanCancelAuction(index)`; повторная проверка при щелчке.
- `tabs/auctions/frame.lua`, `tabs/bids/frame.lua`: Alt-щелчок без выделения не падает.
- `tabs/post/*`, `tabs/settings/core.lua`: выпадающие списки длительности 12/24/48 ч, обработчики `UIDropDownMenu` 3.3.5a (`self.value`), ползунки с дробными значениями, оценка залога через `deposit_estimate`; цена вендора — из `GetItemInfo` без перекладывания предмета в слот продажи.

## Предметы, фильтры, подсказки

- `util/info.lua`: разбор ссылок 3.3.5a (`item:id:ench:gem1:gem2:gem3:gem4:suffix:unique:level`); `item()` с `item_level` и `vendor_price`; заряды через `ITEM_SPELL_CHARGES` с формами множественного числа (ruRU), nil при отсутствии; BoA считается неаукционным; `GetAuctionInvTypes` в 3.3.5a возвращает пары — шаг 2 и `item_slots()`; слоты `INVTYPE_THROWN`/`INVTYPE_RELIC`; `bag_type` через `GetContainerNumFreeSlots` (семейство сумки).
- `core/cache.lua`: новая схема кэша (`item_level`, `vendor_price`), `CACHE_VERSION` — сброс кэша 1.12; `vendor_sell_price` из `GetItemInfo`; цена покупки у торговца пропускает extended cost; заполнение кэша с ограничением скорости.
- `util/filter.lua`: уровни до 80; `left/30m|2h|12h|48h` с псевдонимами `8h → 12h`, `24h → 48h`; защита от nil в фильтрах `item`/`isgear` и `exact`; слоты из `info.item_slots`; распыление по уровню предмета.
- `tabs/search/filter.lua`: уровень до 80, выпадающие списки 3.3.5a, слоты из пар `GetAuctionInvTypes`.
- `core/disenchant.lua`: таблицы WotLK по уровню предмета (зелёные/синие/фиолетовые; Infinite Dust, Lesser/Greater Cosmic Essence, Small Dream Shard/Dream Shard, Abyss Crystal); `INVTYPE_RELIC`/`INVTYPE_THROWN`; уровень берётся из кэша клиента, если вызов передал требуемый уровень.
- `core/tooltip.lua`: `hooksecurefunc` на методы `GameTooltip` вместо их замены, без `SetTooltipMoney`; ItemRefTooltip не открывается повторно; награды «на выбор» в квестах; почта (входящие/отправка), гильдбанк, торговля, лут; русские строки подсказок.
- `core/shortcut.lua`: `hooksecurefunc('UseContainerItem')` и `SetItemRef` (ПКМ по ссылке закрывает ItemRefTooltip).
- `core/crafting.lua`: стоимость крафта только для TradeSkill (окна Craft в 3.3.5a нет), `HookScript`.

## Интерфейс

- `gui/core.lua`, `gui/listing.lua`, `gui/item_listing.lua`, `gui/theme.lua`, `frame.lua`: `self` в обработчиках, `FauxScrollFrame_OnVerticalScroll(self, offset, ...)`, `SetWordWrap` с проверкой, текстура подсветки — встроенная `Interface\WorldStateFrame\WorldStateFinalScore-Highlight` (в оригинале — несуществующий путь `EasyAH-AddOn`).
- `Bindings.xml` + `localization.lua`: клавиша `EASYAH_POST` («Post selected item» / «Выставить выбранный предмет (кнопка Post)»), функция `EasyAH_PostAuctionsBind` вместо глобальной `post_auctions_bind`.

## Тесты

- `tests/`: офлайн-харнесс (Lua 5.1 через `lupa`, макет API 3.3.5a, сценарий из 20 шагов), см. `TESTING.md`.
- `tests/test_wotlk.lua`: автономный модульный тест на `luajit` без внешних зависимостей.

---

# 3.3.5a-port2 — Улучшения API 3.3.5a и новые функции

- **GetAll-сканирование (`core/scan.lua`, `tabs/search/results.lua`, `tabs/search/frame.lua`):**
  - Поддержка `QueryAuctionItems(..., true)` и `select(2, CanSendAuctionQuery())`.
  - Потоковая пакетная обработка (Chunking по 200 лотов за кадр с `EasyAH.wait()`), исключающая зависание клиента при обходе десятков тысяч записей.
  - Кнопка «GetAll» в верхней панели поиска с отслеживанием кулдауна (~15 мин).
  - Автоматическое обновление рыночной истории и минимальных выкупов для всего аукциона.

- **Нативный мультиселл (`core/post.lua`, `core/safety.lua`):**
  - Выставление однотипных стаков через нативный вызов `StartAuction(bid, buyout, duration, stackSize, numStacks)` с `numStacks > 1`.
  - Слой безопасности `safety.begin_multisell` с подпиской на нативные события `AUCTION_MULTISELL_START`, `AUCTION_MULTISELL_UPDATE` и `AUCTION_MULTISELL_FAILURE`.
  - Плавное обновление прогресса без необходимости поштучного разбиения пачек и ожидания подтверждения каждого отдельного лота.

- **Серверная сортировка (`core/scan.lua`, `tabs/search/results.lua`):**
  - Быстрое и надёжное сканирование рынка в Post All без блокировок.
  - По умолчанию пагинированный поиск сортируется по `buyout`, позволяя моментально находить самые выгодные предложения на первой странице (`page = 0`).

- **Учет продаж через почтовые квитанции (`core/sales.lua`, `EasyAH.toc`, `core/tooltip.lua`):**
  - Новый модуль `EasyAH.core.sales` для отслеживания входящих почтовых квитанций (`GetInboxInvoiceInfo` при `MAIL_INBOX_UPDATE`).
  - Фиксация покупателя, цены, комиссии аукциона, возвращенного залога и чистой прибыли в `faction_data.sales_history`.
  - Окно журнала продаж «Sales Log» и вывод истории продаж («Продано: N шт., средняя цена...») в тултипах предметов.

- **Рефакторинг тултипов (`core/tooltip.lua`):**
  - Подписка через нативный скрипт `GameTooltip:HookScript("OnTooltipSetItem")` и `ItemRefTooltip:HookScript("OnTooltipSetItem")` с получением ссылки через `self:GetItem()`.
  - Надежное отображение данных EasyAH при вызовах из сторонних аддонов сумок и интерфейса.
  - Расширенная защита от дублирования строк.

- **Фильтр по уровню предметов ilvl (`util/filter.lua`, `tabs/search/filter.lua`, `tabs/search/frame.lua`, `gui/auction_listing.lua`):**
  - Фильтры `min-ilvl` и `max-ilvl` в парсере фильтров и в конструкторе поиска.
  - Поля ввода диапазона iLvl в конструкторе фильтров.
  - Отображение реального уровня предмета (`item_level`) в колонке «Lvl» таблицы результатов, если он выше требуемого уровня.

- **Категории Символов и Камней (`tabs/search/filter.lua`, `tabs/search/frame.lua`):**
  - Кнопки быстрого выбора категорий `Glyphs` (Class 16) и `Gems` (Class 3) в интерфейсе Filter Builder с поддержкой локализаций (enUS, ruRU).

- **Сканер и авто-отмена перебитых аукционов (`tabs/auctions/core.lua`, `tabs/auctions/frame.lua`, `gui/auction_listing.lua`):**
  - Функция «Check Undercuts»: фоновое сканирование рынка для активных собственных аукционов, выявление лотов с более низкой ценой конкурентов.
  - Подсветка перебитых аукционов статусом «Undercut (Xg)» в колонке «Status / Bidder».
  - Функция и кнопка «Cancel Undercuts»: безопасная пошаговая отмена всех перебитых лотов.

- **Корректная обработка предметов с нулевой ценой продажи вендору (`core/cache.lua`, `core/post.lua`, `core/tooltip.lua`, `tabs/post/core.lua`):**
  - Материалы начертания (чернила, пигменты), распыления, символы и квестовые предметы больше не вызывают блокирующую ошибку «Vendor price unknown». Для таких предметов цена вендора считается равной 0, а залог рассчитывается от базовой минимальной ставки.

- **Авто-выбор конкурентной цены и наглядное отображение на вкладке Post (`tabs/post/core.lua`, `tabs/post/frame.lua`):**
  - При завершении сканирования аддон автоматически выбирает самый дешевый конкурирующий выкуп (или расчетную рыночную цену), подсвечивает его в таблице и сразу подставляет вычисленные цены за единицу в поля «Unit Starting Price» и «Unit Buyout Price».
  - Поле сводки теперь наглядно отображает полную стоимость выкупа стака (`Stack Buy: ...`), общую стоимость (`Total: ...`), чистый доход (`Net: ...`) и источник цены, устраняя путаницу с «0c 0%».
  - Снятие выбора по правому клику корректно очищает поля.

---

# GetAll в WoW 3.3.5a

- Один запрос без фильтров с `getAll=true`. Проверяются оба результата `CanSendAuctionQuery()` и 15-минутная пауза для персонажа, в том числе после перезахода.
- Ожидание полной выдачи до 30 секунд без повторной отправки. Неполная выдача и непрочитанные лоты больше не отмечаются как успешный полный скан.
- На время сканирования приостанавливается фоновый обход кэша. Данные копируются из клиента по 500 лотов за кадр, затем обрабатываются по 40. Если при копировании исчез лот, копирование начинается заново без сетевого запроса. Изменения после копирования больше не прерывают обработку снимка.
