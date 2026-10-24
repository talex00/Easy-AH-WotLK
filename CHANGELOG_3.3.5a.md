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
