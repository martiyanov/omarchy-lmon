> Примечание: после аудита пользователь попросил убрать top CPU process; фича удалена, поэтому упоминания о ней в этом историческом ТЗ больше не описывают текущий кандидат. Фиксированный CPU slot 230 и остальные правки раскладки сохранены.

# Аудит вёрстки lmon v1.7.2 (кандидат до релиза)

Нужна независимая оценка **архитектуры раскладки**, не только точечный патч.

## Проект и контекст

`lmon` — виджет Omarchy/Quickshell для панели (QML, QtQuick + QtQuick.Layouts). Popup — это QML `Item` (Quickshell) с `ColumnLayout`; при открытии он рисуется под верхней панелью. Попап фиксированного размера (логические единицы): `panelWidth=376`, `panelHeight=650`.

Файл текущего кандидата приложен: **Panel.qml**.

Сейчас версия 1.7.2 готовится, но ещё не релизится из-за проблем с вёрсткой. В истории уже были регрессии: длинный `Text` с `Layout.fillWidth` раздувал `implicitWidth` всей колонки, и правый отступ становился больше левого. Это лечили явным `Layout.maximumWidth`. Нужно понять, как сделать раскладку устойчивой системно.

## Что пользователь попросил поменять в v1.7.2

1. **Постоянный summary-блок сверху.** В спокойном состоянии он говорит «Всё в порядке» (+ счётчики), при проблеме — заголовок/порог/значение. Главное требование: когда состояние меняется calm → alert → calm, **раскладка не должна прыгать**.
2. **Уменьшить внешние отступы попапа вдвое.** Сделано: `panelPad` 14 → 7, `contentWidth = panelWidth - panelPad*4`.
3. **Шрифты на 1–2 пункта меньше.** Сделано через производные токены: `display 24→22`, `heading 16→14`, `subtitle 13→12`, `body 12→11`, `bodySmall 11→10`.
4. **В CPU alert показывать топ‑1 процесс по CPU за последнюю минуту.** Сделано: `Scripts/top-cpu.sh` (rolling 60s sample через `top -b -n 2 -d 60`: второй снимок = среднее за 60с), строка в CPU alert card: `Top CPU process (1 min): name — N%`. Пока нет первого замера — «measuring…».
5. Мелочи: `100%` на оси CPU больше не касается верхней линии (gutter 30→36); padding карточек RAM/Swap/Disk 6→8; RU-подпись «корневой»; межсекционный `contentColumn.spacing` сейчас 5.

**Эти фичи/размеры не нужно убирать** — ищем, как их уложить без прыжков.

## Текущие константы и факты

- `contentColumn`: **width=348, height=636**, `spacing=5`.
- `summaryCard`: `Layout.preferredHeight=56` (одна и та же карточка всегда, без отдельного condition-alert).
- `cpuAlertCard` и `cpuCalmCard` — взаимоисключающие, обе `Layout.fillHeight: true`, у обеих `implicitHeight: ...Column.implicitHeight + Style.space(15)`.
- В `cpuAlertCard` есть график `alertCpuChart`: сейчас `Layout.minimumHeight=58`, `Layout.preferredHeight=58` (было 64/84).
- В `cpuAlertCard` есть `Layout.fillHeight: true` у карточки и у графика; много `Layout.fillHeight` есть и ниже (RAM cards, network chart, footer), line refs есть в приложенном Panel.qml.
- В `contentColumn` 14 детей; часть скрыта. Дети: header, summaryCard, cpuAlertCard, cpuCalmCard, memory section, memory cards row, network section, network row, net chart, net caption, other section, ..., footer.
- `summaryCard` больше не исчезает; `cpuAlertCard`/`cpuCalmCard` переключаются по `cpuAlertShown`.
- `topCpuText` — строка переменной длины; её `Text` получил `Layout.maximumWidth: root.contentWidth - Style.space(20)`, чтобы не раздувать колонку. Ширина теперь симметрична.

## Blocking-симптом (после всех текущих правок)

Сравнение двух реальных скриншотов 1638×1004 (PNG приложены; шрифт/состояния EN):

- `lmon-calm-en.png` — calm, 30 сэмплов.
- `lmon-cpu-alert-en.png` — CPU alert (100% usage), top-process line уже present.

Секция `MEMORY & STORAGE`:
- calm: y = 529–539 px
- CPU alert: y = 556–565 px
- **сдвиг ≈27px**. Это и есть failing requirement.

Что показывал временный geometry-audit (Timer, удалён из Panel после замера):

```
Calm:
contentColumn: 348 x 636, implicitHeight 561
children (height/implicit/implicitPref):
0:22/19, 1:56/0, 2:255/255 (hidden), 3:210/155 (cpuCalm), ...
4:15/15, 5:76/0, 6:15/15, 7:68/40, 8:72/0, 9:14/14, 10:15/15, 11:0/0, 12:15/15, 13:28/28

CPU alert (после шага chart 64/84 -> 58/58):
contentColumn: 348 x 636, implicitHeight 635
children:
0:22/19, 1:56/0, 2:230/229 (cpuAlert), 3:155/155 (hidden cpuCalm), ...
4:15/15, 5:56/0, 6:15/15, 7:68/40, 8:72/0, 9:14/14, 10:15/15, 11:0/0, 12:15/15, 13:28/28

cpuAlertColumn implicitHeight = 214 (было 240)
его дети (height/implicit): 0:30/30 (header), 1:86/86 (metrics+thermo), 2:60/0 (chart), 3:14/14 (caption), 4:14/14 (top process)
```

До уменьшения chart до 58: `contentColumn.implicitHeight=661` (>636 на 25), memory cards сжимались 76→54, секция memory уезжала/переполнялась. После: `implicitHeight=635` (<=636), карточки уже не сжимаются — но **y memory всё равно не совпадает с calm (сдвиг 27px)**.

Моё подозрение: дело в `Layout.fillHeight:true` и в том, что free space раздаётся гибким детям по-разному. Calm implicit 561 (75px свободных уходит в гибкие блоки), alert implicit 635 (1px свободного). Поэтому недостаточно сделать `implicitHeight <= height`: нужен равный итоговый layout в обоих состояниях (или жёстко закреплённые зоны).

## Что прошу сделать (аудит)

1. **Диагноз.** Объясни точную причину сдвига 27px и почему `implicitHeight=635<=636` его не устраняет. Какие именно `Layout.fillHeight`/implicit/распределение свободного места/ширины участвуют; что было бы хрупко.
2. **Архитектурное решение для no-jump.** Предложи конкретную QML-схему (можно псевдокод + набор правил и точные числа под `376×650`, `content 348×636`):
   - как гарантировать, что summary / CPU-зона / memory / network / footer стоят на одинаковых y в calm и alert;
   - что делать с разной высотой `cpuAlertCard` vs `cpuCalmCard` и с `topCpuText` (measuring ↔ value, EN/RU, длинные имена процессов);
   - стоит ли задавать общий fixed height (max из двух состояний), убирать fillHeight, вводить слои/StackLayout/anchors/scroll, резервировать высоту; как не получить пустые дыры и переполнение.
   - При масштабировании шрифтов/EN↔RU.
3. **Минимальный безопасный набор правок в текущем Panel.qml** (что менять, что не трогать). Критика нашей последней подгонки chart 58 — это ок или костыль?
4. **Тесты вёрстки.** Какие автоматические инварианты/логи проверять, чтобы такой сдвиг ловился (например, лог geometry до/после смены state, допуск 1px; проверка implicitWidth <= width; проверка фактических y; ширины отступов). Какие конкретно пороги и как их выразить в QML/тесте.
5. Если считаешь, что исходная постановка «ничего не двигается» должна решаться иначе (например, фиксированная высота alert-зоны / заранее рассчитанные размеры / не показывать dynamic text в блоке), — скажи прямо.

Нужен короткий конкретный ответ: диагноз → рекомендуемая схема → минимальные правки → тесты. Не предлагай убирать новые фичи; это кандидат v1.7.2 до релиза.

### Приложения
- `Panel.qml` (текущий кандидат, без временного отладочного Timer)
- `lmon-calm-en.png` (calm, 30 samples)
- `lmon-cpu-alert-en.png` (CPU alert + top process)


---

## Итог аудита GPT и внедрение

GPT постановил **NO-GO** для версии до фикса: `Layout.fillHeight` распределял разное количество свободного места (calm implicitHeight 561 → CPU +55, memory +20; alert 635 → всего +1), поэтому memory уезжала на ~27 px. Рекомендация — одна CPU‑зона фиксированной высоты.

Внедрено:
- общий `cpuSlot` высотой **230** (`Layout.minimumHeight=preferredHeight=maximumHeight`), внутри `cpuCalmCard` / `cpuAlertCard` с `anchors.fill: parent`; их собственные `Layout.fillHeight`/`implicitHeight` убраны;
- memory cards: `Layout.minimumHeight=preferredHeight=maximumHeight=56`, `fillHeight:false`;
- после этого measurement в QML: `contentColumn 348×636, implicitHeight 636` и одинаковые y прямых детей в calm и CPU alert:
  header 0, summary 27, CPU slot 88/h230, memory title 328, memory cards 348, network 414/434/507/584, footer 608;
- `cpuAlertColumn.implicitHeight` ≤ доступной зоны; `topCpuText` остаётся в одну строку, с `elide` и ограниченной шириной;
- host‑тесты: 12/12; геометрия проверена в VM временным `LMON-GEOM4` логом, затем instrumentation удалён;
- скриншоты проверены: calm и CPU alert больше не смещают memory при переключении.

Рекомендация на будущее от GPT: для экстремального масштаба шрифтов/доп. колонок нужен fallback (scroll details при фиксированных header/summary/footer), а не автоматическое сжатие всего текста.


## Post-audit correction of horizontal padding

After the GPT-approved geometry fix, the user found the right margin was still
smaller than the left. Root cause: only `panelPad` was halved to 7 while
`KeyboardPanel.padding` remained 14. The parent width was 344 while
`contentColumn` was 348 at x=7 → 11px overflow to the right. Fixed:

- `KeyboardPanel.padding: Math.max(4, root.panelPad - 2)` → 5;
- `contentColumn.width: parent.width - root.panelPad * 2` → 348;
- `contentWidth` is assigned in `contentColumn.onWidthChanged` (a direct
  binding to the column across the nested Component stayed 0 and broke
  `networkLinkWidth`).

Measured final geometry: parent 362×650, contentColumn 348×636, x/y 7;
left/right = 7/7, top/bottom = 7/7; `root.contentWidth=348`;
`networkLinkWidth=70`. Host tests 13/13.
