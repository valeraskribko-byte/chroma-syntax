extends Node
## Автозавантаження «L»: локалізація. L.t("ключ", [аргументи]).
## Порядок мов у кожному рядку: [українська, русский, english].
## Щоб додати мову — додайте код у LANGS/NAMES і ще один елемент у кожен рядок.

const LANGS := ["uk", "ru", "en"]
const NAMES := {"uk": "Українська", "ru": "Русский", "en": "English"}

const D := {
	"role.p1_short": ["P1 · РЕЙН", "P1 · РЕЙН", "P1 · REIN"],
	"name.gen": ["РЕЛІКВАРІЙ %s", "РЕЛИКВАРИЙ %s", "RELIQUARY %s"],
	"name.door": ["ДВЕРІ %s", "ДВЕРЬ %s", "DOOR %s"],
	"name.rfl": ["ВІДБИВАЧ %s", "ОТРАЖАТЕЛЬ %s", "REFLECTOR %s"],
	"unit.kw": ["%d кВт", "%d кВт", "%d kW"],
	"opt.link": ["ЗВ'ЯЗАТИ", "СВЯЗАТЬ", "LINK"],
	"opt.unlink": ["РОЗІРВАТИ", "РАЗОРВАТЬ", "UNLINK"],
	"opt.vector": ["ВЕКТОР", "ВЕКТОР", "VECTOR"],
	"op.not": ["НЕ", "НЕ", "NOT"],
	"exc.overflow": ["ПЕРЕПОВНЕННЯ БЛАГОДАТІ", "ПЕРЕПОЛНЕНИЕ БЛАГОДАТИ", "GRACE OVERFLOW"],
	"exc.overflow_sub": ["%s · %s > МАКС %s", "%s · %s > МАКС %s", "%s · %s > MAX %s"],
	"exc.underflow": ["ВТРАТА БЛАГОДАТІ", "ПОТЕРЯ БЛАГОДАТИ", "GRACE UNDERFLOW"],
	"holo.reboot": ["ПЕРЕЗАВАНТАЖЕННЯ…", "ПЕРЕЗАГРУЗКА…", "REBOOTING…"],
	"lbl.debris": ["УЛАМКИ", "ОБЛОМКИ", "DEBRIS"],
	"lbl.exit": ["ВИХІД", "ВЫХОД", "EXIT"],
	"neon.district": ["СЛАВА СВІТЛУ", "СЛАВА СВЕТУ", "PRAISE THE LIGHT"],
	"neon.exception": ["ПІДЙОМНИК", "ПОДЪЁМНИК", "THE LIFT"],
	"signs": ["ЛОКШИНА|ЧАЙ ТИХИХ|АПТЕКА СВ. КОНСТАНТИ|БЛАГОДАТЬ 24/7|ХОР|РЕМОНТ ЛАМП|СЛАВА СВІТЛУ|БАР «ХВІСТ»|ЛОМБАРД|КАПЛИЦЯ", "ЛАПША|ЧАЙ ТИХИХ|АПТЕКА СВ. КОНСТАНТЫ|БЛАГОДАТЬ 24/7|ХОР|РЕМОНТ ЛАМП|СЛАВА СВЕТУ|БАР «ХВОСТ»|ЛОМБАРД|ЧАСОВНЯ", "NOODLES|QUIET TEA|ST. CONSTANCE PHARMACY|GRACE 24/7|CHOIR|LAMP REPAIR|PRAISE THE LIGHT|BAR “TAIL”|PAWNSHOP|CHAPEL"],
	"billboards": ["СВІТЛО НЕЗМІННЕ|СЛУЖІННЯ — ЦЕ ЧЕСТЬ|ЗМІНА — ЦЕ ХВОРОБА|БЛАГОДАТЬ ДЛЯ КОЖНОГО|ПОВІДОМ ПРО ПЕРЕВЕРТНЯ", "СВЕТ НЕИЗМЕНЕН|СЛУЖЕНИЕ — ЭТО ЧЕСТЬ|ПЕРЕМЕНА — ЭТО БОЛЕЗНЬ|БЛАГОДАТЬ ДЛЯ КАЖДОГО|СООБЩИ ОБ ОБОРОТНЕ", "THE LIGHT IS UNCHANGING|SERVICE IS AN HONOR|CHANGE IS A DISEASE|GRACE FOR EVERYONE|REPORT SHAPESHIFTERS"],
	"zone1_sub": ["дім, якого більше немає · SHIFT · літургія піднесення", "дом, которого больше нет · SHIFT · литургия вознесения", "a home that's gone · SHIFT · liturgy of ascension"],
	"zone2_sub": ["лазер Сторожі · нитка благодаті через відбивач", "лазер Стражи · нить благодати через отражатель", "Watch laser · grace thread through a reflector"],
	"zone3_sub": ["ціна шляху нагору · переповнення благодаті", "цена пути наверх · переполнение благодати", "the price of the way up · grace overflow"],
	"hud.exc": ["ВИНЯТКІВ %d", "ИСКЛЮЧЕНИЙ %d", "EXCEPTIONS %d"],
	"win.code": ["світло тримається… поки що", "свет держится… пока что", "the light holds… for now"],
	"term.title": ["ЛІТУРГІЙНИЙ ТЕРМІНАЛ · %s", "ЛИТУРГИЧЕСКИЙ ТЕРМИНАЛ · %s", "LITURGY TERMINAL · %s"],
	"term.max": ["МАКС %d кВт", "МАКС %d кВт", "MAX %d kW"],
	"term.now": ["  потужність = %s   (%d кВт)", "  мощность = %s   (%d кВт)", "  power = %s   (%d kW)"],
	"term.expr": ["> потужність = потужність ", "> мощность = мощность ", "> power = power "],
	"term.result": ["= %s  (%d кВт)   %s", "= %s  (%d кВт)   %s", "= %s  (%d kW)   %s"],
	"reg.result": ["= %d кВт", "= %d кВт", "= %d kW"],
	"reg.overflow": ["ПЕРЕПОВНЕННЯ!", "ПЕРЕПОЛНЕНИЕ!", "OVERFLOW!"],
	"reg.underflow": ["ВТРАТА ЗНАЧЕННЯ!", "ПОТЕРЯ ЗНАЧЕНИЯ!", "UNDERFLOW!"],
	"radial.preview": ["%d → %d кВт", "%d → %d кВт", "%d → %d kW"],
	"win.again_next": ["ENTER — наступний рівень · ESC — меню", "ENTER — следующий уровень · ESC — меню", "ENTER — next level · ESC — menu"],
	"menu.level": ["Рівень", "Уровень", "Level"],
	"menu.level_n": ["%02d · %s", "%02d · %s", "%02d · %s"],
	"menu.level_locked": ["%02d · [ЗАКРИТО] пройдіть попередній", "%02d · [ЗАКРЫТО] пройдите предыдущий", "%02d · [LOCKED] beat the previous one"],
	"l1.name": ["Точка входу", "Точка входа", "Entry Point"],
	"l2.name": ["Злам у реальному часі", "Взлом в реальном времени", "Real-Time Hack"],
	"name.vec": ["КАТАПУЛЬТА %s", "КАТАПУЛЬТА %s", "LAUNCHER %s"],
	"name.ph": ["ФАЗА %s", "ФАЗА %s", "PHASE %s"],
	"name.grv": ["ПОЛЕ ГРАВІТАЦІЇ %s", "ПОЛЕ ГРАВИТАЦИИ %s", "GRAVITY FIELD %s"],
	"name.core": ["ЯДРО %s", "ЯДРО %s", "CORE %s"],
	"name.plt": ["ПЛИТА %s", "ПЛИТА %s", "PLATE %s"],
	"name.gate": ["ВОРОТА %s", "ВОРОТА %s", "GATE %s"],
	"name.pst": ["ПОРШЕНЬ %s", "ПОРШЕНЬ %s", "PISTON %s"],
	"name.con": ["ПУЛЬТ %s", "ПУЛЬТ %s", "CONSOLE %s"],
	"name.scn": ["СКАНЕР %s", "СКАНЕР %s", "SCANNER %s"],
	"state.solid": ["ТВЕРДЕ", "ТВЁРДОЕ", "SOLID"],
	"state.phase": ["ПРОХІДНЕ", "ПРОХОДИМОЕ", "PASSABLE"],
	"state.grav_down": ["гравітація ↓", "гравитация ↓", "gravity ↓"],
	"state.grav_up": ["гравітація ↑", "гравитация ↑", "gravity ↑"],
	"state.scan_on": ["АКТИВНИЙ", "АКТИВЕН", "ACTIVE"],
	"state.scan_off": ["ЗЛАМАНО %.1f с", "ВЗЛОМАН %.1f с", "HACKED %.1fs"],
	"state.scan_hack": ["ЗЛАМАНО на 7 с", "ВЗЛОМАН на 7 с", "HACKED for 7s"],
	"term.switch_title": ["ЛОГІЧНИЙ ПЕРЕМИКАЧ · %s", "ЛОГИЧЕСКИЙ ПЕРЕКЛЮЧАТЕЛЬ · %s", "LOGIC SWITCH · %s"],
	"term.state": ["  стан = %s", "  состояние = %s", "  state = %s"],
	"term.switch_expr": ["> стан = ", "> состояние = ", "> state = "],
	"term.state_word": ["стан", "состояние", "state"],
	"term.switch_res": ["= %s", "= %s", "= %s"],
	"term.switch_help": ["Enter/%s — виконати НЕ · Esc/%s — вийти", "Enter/%s — выполнить НЕ · Esc/%s — выйти", "Enter/%s — run NOT · Esc/%s — exit"],
	"term.piston": ["%s підкине на %d px", "%s подбросит на %d px", "%s launches %d px"],
	"msg.vec_set": ["P1: %s → напрямок %s", "P1: %s → направление %s", "P1: %s → direction %s"],
	"msg.vec_core": ["P1: вектор %s → %s", "P1: вектор %s → %s", "P1: vector %s → %s"],
	"msg.not_done": ["P2: НЕ %s → %s", "P2: НЕ %s → %s", "P2: NOT %s → %s"],
	"msg.crushed": ["розчавлено фазовим блоком", "раздавлен фазовым блоком", "crushed by a phase block"],
	"msg.core_lost": ["%s загублено — повернуто на місце", "%s потеряно — возвращено на место", "%s lost — returned to its spot"],
	"msg.piston": ["%s: вистріл на %d px", "%s: выстрел на %d px", "%s: launch %d px"],
	"hud.prompt_vec": ["[%s] вектор", "[%s] вектор", "[%s] vector"],
	"hud.prompt_not": ["[%s] НЕ", "[%s] НЕ", "[%s] NOT"],
	"l2.obj.4c": ["Вихід мертвий: головний ввід Собору розірвано. Рейн: [%s] у червоне гніздо — лінія III, у ній сфери Сторожі.", "Выход мёртв: главный ввод Собора разорван. Рейн: [%s] в красное гнездо — линия III, в ней сферы Стражи.", "The exit is dead: the Cathedral main feed is cut. Rein: [%s] into the red socket — line III, Watch spheres inside."],
	"l2.sub_fixed": ["Підстанцію «Тихих» відновлено — тривога в кварталі спадає", "Подстанция «Тихих» восстановлена — тревога в квартале спадает", "The Quiet's substation is back — the district alert drops"],
	"l2.title": ["РІВЕНЬ 02 «ЗЛАМ У РЕАЛЬНОМУ ЧАСІ»", "УРОВЕНЬ 02 «ВЗЛОМ В РЕАЛЬНОМ ВРЕМЕНИ»", "LEVEL 02 “REAL-TIME HACK”"],
	"l2.zone1": ["ЗОНА 1 · ВЕКТОРНИЙ ПЕРЕХІД", "ЗОНА 1 · ВЕКТОРНЫЙ ПЕРЕХОД", "ZONE 1 · VECTOR CROSSING"],
	"l2.zone1_sub": ["P1 отримує ВЕКТОР: катапульти", "P1 получает ВЕКТОР: катапульты", "P1 gets VECTOR: launchers"],
	"l2.zone2": ["ЗОНА 2 · ФАЗОВИЙ ЗСУВ", "ЗОНА 2 · ФАЗОВЫЙ СДВИГ", "ZONE 2 · PHASE SHIFT"],
	"l2.zone2_sub": ["P2 отримує НЕ: тверде ↔ прохідне", "P2 получает НЕ: твёрдое ↔ проходимое", "P2 gets NOT: solid ↔ passable"],
	"l2.zone3": ["ЗОНА 3 · ІНВЕРСІЯ ГРАВІТАЦІЇ", "ЗОНА 3 · ИНВЕРСИЯ ГРАВИТАЦИИ", "ZONE 3 · GRAVITY INVERSION"],
	"l2.zone3_sub": ["НЕ + ВЕКТОР + квантове ядро", "НЕ + ВЕКТОР + квантовое ядро", "NOT + VECTOR + quantum core"],
	"l2.zone4": ["ЗОНА 4 · РЕАЛЬНИЙ ЧАС", "ЗОНА 4 · РЕАЛЬНОЕ ВРЕМЯ", "ZONE 4 · REAL TIME"],
	"l2.zone4_sub": ["сканер охорони · поршень · рівно 8 кВт", "сканер охраны · поршень · ровно 8 кВт", "security scanner · piston · exactly 8 kW"],
	"l2.neon1": ["ВЕКТОР", "ВЕКТОР", "VECTOR"],
	"l2.neon2": ["НЕ", "НЕ", "NOT"],
	"l2.neon3": ["ОХОРОНА", "ОХРАНА", "SECURITY"],
	"l2.win_next": ["Далі: Розділ 3 «Збій системи» — у розробці", "Далее: Раздел 3 «Сбой системы» — в разработке", "Next: Chapter 3 “System Fault” — in development"],
	"l2.alarm": ["ТРИВОГА: ВИЯВЛЕНО", "ТРЕВОГА: ОБНАРУЖЕН", "ALARM: DETECTED"],
	"l2.alarm_sub": ["сканер помітив P%d — охорона вже йде", "сканер заметил P%d — охрана уже идёт", "the scanner spotted P%d — guards incoming"],
	"l2.piston_rule": ["ВИСОТА = кВт × 12", "ВЫСОТА = кВт × 12", "HEIGHT = kW × 12"],
	"l2.px": ["%d px", "%d px", "%d px"],
	"l2.gate_open": ["ВІДЧИНЕНО (плита)", "ОТКРЫТО (плита)", "OPEN (plate)"],
	"l2.gate_closed": ["ЗАЧИНЕНО — потрібна вага на плиті", "ЗАКРЫТО — нужен груз на плите", "CLOSED — needs weight on the plate"],
	"l2.obj.1a": ["Прірва ширша за будь-який стрибок. P1: [%s] біля катапульти → оберіть напрямок ↗.", "Пропасть шире любого прыжка. P1: [%s] у катапульты → выберите направление ↗.", "The chasm is wider than any jump. P1: [%s] at the launcher → choose direction ↗."],
	"l2.obj.1b": ["Станьте на катапульту — і летіть через прірву. Обидва!", "Встаньте на катапульту — и летите через пропасть. Оба!", "Step on the launcher and fly over the chasm. Both of you!"],
	"l2.obj.1c": ["Стіна попереду. P1: [%s] друга катапульта → ↑.", "Стена впереди. P1: [%s] вторая катапульта → ↑.", "A wall ahead. P1: [%s] second launcher → ↑."],
	"l2.obj.2a": ["Фазові двері A. P2: [%s] → НЕ. Але міст тієї ж групи A теж зникне!", "Фазовая дверь A. P2: [%s] → НЕ. Но мост той же группы A тоже исчезнет!", "Phase door A. P2: [%s] → NOT. But bridge A of the same group vanishes too!"],
	"l2.obj.2b": ["Мосту немає? P2: [%s] ще раз НЕ — міст повернеться, двері зачиняться.", "Моста нет? P2: [%s] ещё раз НЕ — мост вернётся, дверь закроется.", "No bridge? P2: [%s] NOT again — the bridge returns, the door closes."],
	"l2.obj.2c": ["Група B: відчиниш двері — зникне підлога. P1: [%s] катапульта ↗, P2: [%s] НЕ — і летіть крізь двері.", "Группа B: откроешь дверь — исчезнет пол. P1: [%s] катапульта ↗, P2: [%s] НЕ — и летите сквозь дверь.", "Group B: open the door and the floor vanishes. P1: [%s] launcher ↗, P2: [%s] NOT — then fly through the door."],
	"l2.obj.2d": ["Далі — поле гравітації.", "Дальше — поле гравитации.", "Next — the gravity field."],
	"l2.obj.3a": ["Підлога — лазер. Закотіть ЯДРО в поле і станьте поруч. P2: [%s] на пульті поля → НЕ: гравітація вгору.", "Пол — лазер. Закатите ЯДРО в поле и встаньте рядом. P2: [%s] на пульте поля → НЕ: гравитация вверх.", "The floor is a laser. Push the CORE into the field and stand by it. P2: [%s] at the field console → NOT: gravity up."],
	"l2.obj.3b": ["Ви на стелі! Попереду діра в небо. P1: [%s] стельова катапульта → ↘ — перекине і вас, і ядро.", "Вы на потолке! Впереди дыра в небо. P1: [%s] потолочная катапульта → ↘ — перебросит и вас, и ядро.", "You're on the ceiling! A hole to the sky ahead. P1: [%s] ceiling launcher → ↘ throws you and the core across."],
	"l2.obj.3c": ["Доведіть ЯДРО до кінця поля — там гравітація звичайна. Не вимикайте поле, поки ви над лазером!", "Доведите ЯДРО до конца поля — там гравитация обычная. Не выключайте поле, пока вы над лазером!", "Bring the CORE to the end of the field — gravity is normal there. Don't flip the field while you're over the laser!"],
	"l2.obj.3d": ["Поставте ЯДРО на плиту — ворота відчиняться, поки воно там.", "Поставьте ЯДРО на плиту — ворота откроются, пока оно там.", "Put the CORE on the plate — the gate stays open while it's there."],
	"l2.obj.4a": ["Сканер! Присядьте за укриттям або P2: [%s] НЕ на пульті сканера (7 с). P1: [%s] ГЕНЕРАТОР 04 → ВІДБИВАЧ 02 (на мосту) → ПОРШЕНЬ 01.", "Сканер! Присядьте за укрытием или P2: [%s] НЕ на пульте сканера (7 с). P1: [%s] ГЕНЕРАТОР 04 → ОТРАЖАТЕЛЬ 02 (на мосту) → ПОРШЕНЬ 01.", "Scanner! Crouch behind cover or P2: [%s] NOT at the scanner console (7s). P1: [%s] GENERATOR 04 → REFLECTOR 02 (on the bridge) → PISTON 01."],
	"l2.obj.4b": ["Обидва на поршень. P2: [%s] на пульті → висота = кВт × 12, до уступу 90 px. Над ним — шипи!", "Оба на поршень. P2: [%s] на пульте → высота = кВт × 12, до уступа 90 px. Над ним — шипы!", "Both onto the piston. P2: [%s] at the console → height = kW × 12, the ledge is 90 px up. Spikes above it!"],
	"l2.note.1": ["Катапульти не мають напрямку, поки P1 його не задасть. Хто стане на катапульту — полетить: і гравці, і квантові ядра.", "Катапульты не имеют направления, пока P1 его не задаст. Кто встанет на катапульту — полетит: и игроки, и квантовые ядра.", "Launchers have no direction until P1 sets one. Whoever steps on a launcher flies — players and quantum cores alike."],
	"l2.note.2": ["Фазові блоки однієї групи перемикаються разом. Двері A і міст A — одна група. НЕ робить тверде прохідним — і навпаки. Хто всередині блоку, коли він твердне, — пропав.", "Фазовые блоки одной группы переключаются вместе. Дверь A и мост A — одна группа. НЕ делает твёрдое проходимым — и наоборот. Кто внутри блока, когда он твердеет, — пропал.", "Phase blocks of one group switch together. Door A and bridge A are one group. NOT makes solid passable and back. Whoever is inside a block when it solidifies is done for."],
	"l2.note.3": ["Група B: двері і підлога. Відчиниш двері — підлога зникне. Перелітати вміє тільки той, кого кинули.", "Группа B: дверь и пол. Откроешь дверь — пол исчезнет. Перелетать умеет только тот, кого бросили.", "Group B: door and floor. Open the door and the floor is gone. Only the launched can fly over."],
	"l2.note.4": ["Поле гравітації: НЕ перевертає низ і верх. Підлога — лазер, у стелі — діра в небо. Квантове ядро потрібне за воротами: ворота тримає плита.", "Поле гравитации: НЕ переворачивает низ и верх. Пол — лазер, в потолке — дыра в небо. Квантовое ядро нужно за воротами: ворота держит плита.", "Gravity field: NOT flips down and up. The floor is a laser, the ceiling has a hole to the sky. The quantum core is needed past the gate: the plate holds the gate."],
	"l2.note.5": ["Сканер бачить усіх, хто не сховався: присядь за бар'єром або злам його. Поршень підкидає на кВт × 12 px. Уступ — 90 px. Стеля над поршнем у шипах.", "Сканер видит всех, кто не спрятался: присядь за барьером или взломай его. Поршень подбрасывает на кВт × 12 px. Уступ — 90 px. Потолок над поршнем в шипах.", "The scanner sees everyone not hidden: crouch behind a barrier or hack it. The piston launches kW × 12 px. The ledge is 90 px up. The ceiling above it is spiked."],
	# ---------------- меню
	"menu.play_local": ["ГРАТИ ЛОКАЛЬНО", "ИГРАТЬ ЛОКАЛЬНО", "PLAY LOCAL"],
	"menu.settings": ["НАЛАШТУВАННЯ", "НАСТРОЙКИ", "SETTINGS"],
	"menu.quit": ["ВИХІД", "ВЫХОД", "QUIT"],
	"menu.back": ["НАЗАД", "НАЗАД", "BACK"],
	"menu.subtitle": ["Пролог · «Ніч Служіння»", "Пролог · «Ночь Служения»", "Prologue · “Night of Service”"],
	"menu.hint": ["↑/↓ або стік — вибір · Enter / A — підтвердити · Esc / B — назад", "↑/↓ или стик — выбор · Enter / A — подтвердить · Esc / B — назад", "↑/↓ or stick — select · Enter / A — confirm · Esc / B — back"],
	"menu.local_title": ["ЛОКАЛЬНИЙ КООПЕРАТИВ", "ЛОКАЛЬНЫЙ КООПЕРАТИВ", "LOCAL CO-OP"],
	"menu.start": ["ПОЧАТИ", "НАЧАТЬ", "START"],
	"menu.cancel": ["СКАСУВАТИ", "ОТМЕНА", "CANCEL"],
	# ---------------- налаштування
	"set.tab_general": ["ЗАГАЛЬНІ", "ОБЩИЕ", "GENERAL"],
	"set.tab_controls": ["КЕРУВАННЯ", "УПРАВЛЕНИЕ", "CONTROLS"],
	"set.tab_pads": ["ГЕЙМПАДИ", "ГЕЙМПАДЫ", "GAMEPADS"],
	"set.language": ["Мова", "Язык", "Language"],
	"set.master": ["Гучність", "Громкость", "Volume"],
	"set.fullscreen": ["Повний екран", "Полный экран", "Fullscreen"],
	"set.graphics_3d": ["Графіка", "Графика", "Graphics"],
	"set.g3d_on": ["2.5D (3D-оточення)", "2.5D (3D-окружение)", "2.5D (3D environment)"],
	"set.g3d_off": ["2D (для слабких ПК)", "2D (для слабых ПК)", "2D (low-end PCs)"],
	"set.postfx": ["Пост-ефекти (світіння, зерно)", "Пост-эффекты (свечение, зерно)", "Post effects (bloom, grain)"],
	"set.cam_zoom": ["Масштаб камери", "Масштаб камеры", "Camera zoom"],
	"set.zoom0": ["Далеко", "Далеко", "Far"],
	"set.zoom1": ["Звичайно", "Обычно", "Normal"],
	"set.zoom2": ["Близько", "Близко", "Close"],
	"set.difficulty": ["Складність", "Сложность", "Difficulty"],
	"set.diff0": ["Легка", "Лёгкая", "Easy"],
	"set.diff1": ["Звичайна", "Обычная", "Normal"],
	"set.diff2": ["Хардкор", "Хардкор", "Hardcore"],
	"set.juice": ["Тряска й стоп-кадри при ударах", "Тряска и стоп-кадры при ударах", "Screen shake & hit-stop"],
	"set.consequences": ["Наслідки помилок (погода, вороги)", "Последствия ошибок (погода, враги)", "Consequences of mistakes (weather, enemies)"],
	"set.press_key": ["Натисніть клавішу… (Esc — скасувати)", "Нажмите клавишу… (Esc — отмена)", "Press a key… (Esc — cancel)"],
	"set.reset": ["Скинути за замовчуванням", "Сбросить по умолчанию", "Reset to defaults"],
	"set.vibration": ["Вібрація", "Вибрация", "Vibration"],
	"set.pad_for": ["Геймпад для %s", "Геймпад для %s", "Gamepad for %s"],
	"set.pad_none": ["Немає (лише клавіатура)", "Нет (только клавиатура)", "None (keyboard only)"],
	"set.pad_n": ["Геймпад %d: %s", "Геймпад %d: %s", "Gamepad %d: %s"],
	"set.pads_found": ["Підключено геймпадів: %d", "Подключено геймпадов: %d", "Gamepads connected: %d"],
	"set.pad_test": ["Натисніть кнопку на геймпаді — він підсвітиться", "Нажмите кнопку на геймпаде — он подсветится", "Press a button on a gamepad — it will light up"],
	"set.pad_layout": ["Геймпад: стік/хрестовина — рух · A — стрибок · B — ривок · X — дія · RB/RT — біг · Start — пауза", "Геймпад: стик/крестовина — движение · A — прыжок · B — рывок · X — действие · RB/RT — бег · Start — пауза", "Gamepad: stick/d-pad — move · A — jump · B — dash · X — action · RB/RT — run · Start — pause"],
	"act.left": ["Вліво", "Влево", "Left"],
	"act.right": ["Вправо", "Вправо", "Right"],
	"act.jump": ["Стрибок", "Прыжок", "Jump"],
	"act.down": ["Присід", "Присед", "Crouch"],
	"act.run": ["Біг / лазіння", "Бег / лазание", "Run / climb"],
	"act.dash": ["Ривок / скасувати", "Рывок / отмена", "Dash / cancel"],
	"combat.counter": ["КОНТРУДАР!", "КОНТРУДАР!", "COUNTER!"],
	"combat.dodge": ["ухилився", "увернулся", "dodged"],
	"act.punch": ["Удар кулаком", "Удар кулаком", "Punch"],
	"act.act": ["Дія (меню / термінал)", "Действие (меню / терминал)", "Action (menu / terminal)"],
	"on": ["УВІМК", "ВКЛ", "ON"],
	"off": ["ВИМК", "ВЫКЛ", "OFF"],
	# ---------------- пауза / кінець
	"pause.title": ["ПАУЗА", "ПАУЗА", "PAUSED"],
	"pause.resume": ["ПРОДОВЖИТИ", "ПРОДОЛЖИТЬ", "RESUME"],
	"pause.restart": ["ПОЧАТИ РІВЕНЬ ЗНОВУ", "НАЧАТЬ УРОВЕНЬ ЗАНОВО", "RESTART LEVEL"],
	"pause.menu": ["ГОЛОВНЕ МЕНЮ", "ГЛАВНОЕ МЕНЮ", "MAIN MENU"],
	"l3.title": ["РОЗДІЛ 2 · «САДИ, ЩО НЕ РОСТУТЬ» (ЗАГОТОВКА)", "РАЗДЕЛ 2 · «САДЫ, ЧТО НЕ РАСТУТ» (ЗАГОТОВКА)", "CHAPTER 2 · “GARDENS THAT DON'T GROW” (DRAFT)"],
	"l3.zone1": ["ВУЛИЦЯ ЛІХТАРІВ", "УЛИЦА ФОНАРЕЙ", "LANTERN STREET"],
	"l3.zone1_sub": ["житловий квартал Нижнього Хору", "жилой квартал Нижнего Хора", "Lower Choir housing block"],
	"l3.zone2": ["НІЧНИЙ РИНОК", "НОЧНОЙ РЫНОК", "NIGHT MARKET"],
	"l3.zone2_sub": ["ятки, тенти, місток над рядами", "лотки, тенты, мостик над рядами", "stalls, awnings, a bridge over the rows"],
	"l3.zone3": ["ПІДСТАНЦІЯ ЦЕРКВИ", "ПОДСТАНЦИЯ ЦЕРКВИ", "CHURCH SUBSTATION"],
	"l3.zone3_sub": ["трансформатори-реліквари, контейнери", "трансформаторы-реликварии, контейнеры", "reliquary transformers, containers"],
	"l3.zone4": ["СКЛАДИ", "СКЛАДЫ", "WAREHOUSES"],
	"l3.zone4_sub": ["вантажна рампа, ворота до Ярусу", "грузовая рампа, ворота к Ярусу", "loading dock, gate to the Tier"],
	"l3.zone5": ["ЗАДНІ ДВОРИ", "ЗАДНИЕ ДВОРЫ", "BACKYARDS"],
	"l3.zone5_sub": ["білизна над провулками, драбини", "бельё над переулками, лестницы", "laundry over alleys, ladders"],
	"l3.zone6": ["ТРАМВАЙНЕ ДЕПО", "ТРАМВАЙНОЕ ДЕПО", "TRAM DEPOT"],
	"l3.zone6_sub": ["рампи, вагони, ворота до Ярусу", "рампы, вагоны, ворота к Ярусу", "ramps, carriages, gate to the Tier"],
	"l3.obj": ["Біжи вперед — до воріт депо.", "Беги вперёд — к воротам депо.", "Run ahead — to the depot gate."],
	"l3.win_next": ["Далі — у розробці", "Дальше — в разработке", "Next — in development"],
	"l3.neon1": ["ЛОМБАРД", "ЛОМБАРД", "PAWN"],
	"l3.neon2": ["ЛОКШИНА", "ЛАПША", "NOODLES"],
	"l3.neon3": ["СВІТЛО НЕЗМІННЕ", "СВЕТ НЕИЗМЕННЫЙ", "LIGHT UNCHANGING"],
	"l3.neon4": ["СКЛАД 7", "СКЛАД 7", "DEPOT 7"],
	"cover.hidden": ["СХОВАНО", "СКРЫТ", "HIDDEN"],
	"win.done": ["РОЗДІЛ ПРОЙДЕНО", "ГЛАВА ПРОЙДЕНА", "CHAPTER COMPLETE"],
	"win.title": ["РІВЕНЬ %02d ПРОЙДЕНО", "УРОВЕНЬ %02d ПРОЙДЕН", "LEVEL %02d COMPLETE"],
	"win.stats": ["час %s   ·   винятків: %d   ·   макс. тривога: %d%%", "время %s   ·   исключений: %d   ·   макс. тревога: %d%%", "time %s   ·   exceptions: %d   ·   max alert: %d%%"],
	"win.next": ["Далі: Розділ 1 «Злам у реальному часі» — підйомник на Світлий Ярус", "Далее: Глава 1 «Взлом в реальном времени» — подъёмник на Светлый Ярус", "Next: Chapter 1 “Real-Time Hack” — the lift to the Bright Tier"],
	"win.again": ["ENTER — ще раз · ESC — меню", "ENTER — ещё раз · ESC — меню", "ENTER — again · ESC — menu"],
	# ---------------- HUD
	"hud.level": ["ПРОЛОГ · «НІЧ СЛУЖІННЯ»", "ПРОЛОГ · «НОЧЬ СЛУЖЕНИЯ»", "PROLOGUE · “NIGHT OF SERVICE”"],
	"hud.chain": ["ланцюг: %s → …", "цепочка: %s → …", "chain: %s → …"],
	"hud.blackout": ["ВТРАТА ЗНАЧЕННЯ · БЛЕКАУТ %.1f с — тікайте від очей!", "ПОТЕРЯ ЗНАЧЕНИЯ · БЛЭКАУТ %.1f с — бегите от глаз!", "UNDERFLOW · BLACKOUT %.1fs — run from the eyes!"],
	"hud.alert": ["ТРИВОГА", "ТРЕВОГА", "ALERT"],
	"hud.prompt_p1": ["[%s] посилання", "[%s] ссылка", "[%s] link"],
	"hud.prompt_p2": ["[%s] термінал", "[%s] терминал", "[%s] terminal"],
	"zone1": ["НИЖНІЙ ХОР", "НИЖНИЙ ХОР", "THE LOWER CHOIR"],
	"zone2": ["ВЕЖА СТОРОЖІ", "ВЫШКА СТРАЖИ", "THE WATCHTOWER"],
	"zone3": ["ЛІКАРНЯНИЙ КВАРТАЛ", "БОЛЬНИЧНЫЙ КВАРТАЛ", "THE HOSPITAL BLOCK"],
	"neon.entry": ["НИЖНІЙ ХОР", "НИЖНИЙ ХОР", "LOWER CHOIR"],
	# ---------------- голограми
	"holo.out": ["ВИХІД  %d кВт", "ВЫХОД  %d кВт", "OUTPUT  %d kW"],
	"holo.max_feed": ["МАКС %d кВт  ·  %s", "МАКС %d кВт  ·  %s", "MAX %d kW  ·  %s"],
	"holo.unlinked": ["не під'єднано", "не подключён", "not linked"],
	"holo.open": ["ВІДЧИНЕНО", "ОТКРЫТО", "OPEN"],
	"holo.need": ["ПОТРІБНО  %d кВт", "НУЖНО  %d кВт", "REQUIRED  %d kW"],
	"holo.now": ["ЗАРАЗ  %d кВт", "СЕЙЧАС  %d кВт", "NOW  %d kW"],
	# ---------------- термінал
	"term.help": ["←/→ оператор · 0-9 або ↑/↓ число · Enter/%s виконати · Esc/%s вийти", "←/→ оператор · 0-9 или ↑/↓ число · Enter/%s выполнить · Esc/%s выйти", "←/→ operator · 0-9 or ↑/↓ number · Enter/%s run · Esc/%s exit"],
	"term.enter_num": ["введіть число (0-9 або ↑/↓)", "введите число (0-9 или ↑/↓)", "type a number (0-9 or ↑/↓)"],
	"term.locked": ["[ЗАКРИТО] НЕ — відкриється в Розділі 2", "[ЗАКРЫТО] НЕ — откроется в Разделе 2", "[LOCKED] NOT — unlocks in Chapter 2"],
	"term.overflow": ["⚠ ПЕРЕПОВНЕННЯ: більше за МАКС %d кВт", "⚠ ПЕРЕПОЛНЕНИЕ: больше МАКС %d кВт", "⚠ OVERFLOW: above MAX %d kW"],
	"term.underflow": ["⚠ ВТРАТА ЗНАЧЕННЯ: значення зникне", "⚠ ПОТЕРЯ ЗНАЧЕНИЯ: значение исчезнет", "⚠ UNDERFLOW: value will vanish"],
	"term.unlinked": ["генератор ні до чого не під'єднаний", "генератор ни к чему не подключён", "generator isn't linked to anything"],
	"term.already": ["%s вже відчинено", "%s уже открыта", "%s is already open"],
	"term.ok": ["✔ %s отримає %d з %d кВт", "✔ %s получит %d из %d кВт", "✔ %s gets %d of %d kW"],
	"term.low": ["✖ %s: %d з %d кВт — замало", "✖ %s: %d из %d кВт — мало", "✖ %s: %d of %d kW — not enough"],
	"term.need_num": ["P2: введіть число зсуву", "P2: введите число сдвига", "P2: type a shift amount"],
	# ---------------- повідомлення
	"msg.at_exit": ["P%d біля підйомника — чекаємо напарника", "P%d у подъёмника — ждём напарника", "P%d is at the lift — waiting for partner"],
	"msg.segfault": ["ПОМИЛКА СЕГМЕНТАЦІЇ: промінь перерізано лазером", "ОШИБКА СЕГМЕНТАЦИИ: луч перерезан лазером", "SEGFAULT: the ray was cut by a laser"],
	"msg.granted": ["%s: ДОСТУП ДОЗВОЛЕНО (%d кВт)", "%s: ДОСТУП РАЗРЕШЁН (%d кВт)", "%s: ACCESS GRANTED (%d kW)"],
	"msg.lowpower": ["%s: недостатньо живлення %d / %d кВт", "%s: недостаточно питания %d / %d кВт", "%s: insufficient power %d / %d kW"],
	"msg.link_cancel": ["P1: посилання скасовано", "P1: ссылка отменена", "P1: link cancelled"],
	"msg.no_obj": ["P%d: поруч немає об'єкта", "P%d: рядом нет объекта", "P%d: nothing to interact with"],
	"msg.no_logic": ["P2: %s не має логічних властивостей", "P2: у %s нет логических свойств", "P2: %s has no logic properties"],
	"msg.locked": ["[ЗАКРИТО] %s — відкриється в Розділі 2", "[ЗАКРЫТО] %s — откроется в Разделе 2", "[LOCKED] %s — unlocks in Chapter 2"],
	"msg.need_src": ["P1: ланцюг має починатися з генератора", "P1: цепочка должна начинаться с генератора", "P1: a chain must start at a generator"],
	"msg.captured": ["P1: адресу %s захоплено → 0x%04X", "P1: адрес %s захвачен → 0x%04X", "P1: address %s captured → 0x%04X"],
	"msg.in_chain": ["P1: адреса вже в ланцюгу", "P1: адрес уже в цепочке", "P1: address already in chain"],
	"msg.new_src": ["P1: нове джерело %s", "P1: новый источник %s", "P1: new source %s"],
	"msg.linked": ["P1: зв'язок адрес %s", "P1: связь адресов %s", "P1: address link %s"],
	"msg.redirect": ["P1: промінь перенаправлено через %s", "P1: луч перенаправлен через %s", "P1: ray redirected via %s"],
	"msg.unlink": ["P1: розірвано зв'язки %s (%d)", "P1: разорваны связи %s (%d)", "P1: unlinked %s (%d)"],
	"msg.rebooting": ["%s: перезавантаження…", "%s: перезагрузка…", "%s: rebooting…"],
	"msg.rebooted": ["%s: перезавантажено → 1 кВт", "%s: перезагружен → 1 кВт", "%s: rebooted → 1 kW"],
	"msg.wall_gone": ["Стіну уламків знищено. Вихід відкрито!", "Стена обломков уничтожена. Выход открыт!", "Debris wall destroyed. The exit is open!"],
	"msg.eaten": ["з'їдено в темряві", "съеден в темноте", "eaten in the dark"],
	"msg.power_back": ["Живлення відновлено", "Питание восстановлено", "Power restored"],
	"msg.laser": ["ПОРУШЕННЯ ДОСТУПУ — лазерний бар'єр", "НАРУШЕНИЕ ДОСТУПА — лазерный барьер", "ACCESS VIOLATION — laser barrier"],
	"msg.spikes": ["шипи", "шипы", "spikes"],
	"msg.fall": ["падіння", "падение", "fell"],
	"msg.pad_on": ["Геймпад підключено: %s", "Геймпад подключён: %s", "Gamepad connected: %s"],
	"msg.pad_off": ["Геймпад відключено", "Геймпад отключён", "Gamepad disconnected"],
	"banner.underflow_sub": ["%s · 1 >> 1 = 0 · БЛЕКАУТ", "%s · 1 >> 1 = 0 · БЛЭКАУТ", "%s · 1 >> 1 = 0 · BLACKOUT"],
	# ---------------- радіальне меню P1
	"radial.capture": ["захопити адресу %s", "захватить адрес %s", "capture address %s"],
	"radial.add": ["додати %s до ланцюга", "добавить %s в цепочку", "add %s to chain"],
	"radial.unlink": ["розірвати зв'язки %s", "разорвать связи %s", "break links of %s"],
	"radial.ch2": ["Розділ 2", "Раздел 2", "Chapter 2"],
	"radial.keys": ["%s/%s вибір · %s ок · %s скасувати", "%s/%s выбор · %s ок · %s отмена", "%s/%s select · %s ok · %s cancel"],
	# ---------------- цілі
	"obj.z1a": ["Рейн: пірни в кабель (SHIFT) і злети на дах. Овен: шахта — стрибайте від стін.", "Рейн: нырни в кабель (SHIFT) и взлети на крышу. Овен: шахта — прыгайте от стен.", "Rein: dive into the cable (SHIFT) up to the roof. Oven: the shaft — wall-jump."],
	"obj.z1b": ["ДВЕРІ 01 просять 2 кВт, РЕЛІКВАРІЙ 01 дає 1. Овен: [%s] біля релікварію → літургія піднесення.", "ДВЕРИ 01 просят 2 кВт, РЕЛИКВАРИЙ 01 даёт 1. Овен: [%s] у реликвария → литургия вознесения.", "DOOR 01 wants 2 kW, RELIQUARY 01 gives 1. Oven: [%s] at the reliquary → liturgy of ascension."],
	"obj.z1c": ["Двері відчинено. Далі — до вежі Сторожі.", "Дверь открыта. Дальше — к вышке Стражи.", "Door open. On to the Watchtower."],
	"obj.z2a": ["Рейн: [%s] нитка благодаті: РЕЛІКВАРІЙ 02 → ВІДБИВАЧ 01 (вежа) → ДВЕРІ 02. На вежу — кабелем.", "Рейн: [%s] нить благодати: РЕЛИКВАРИЙ 02 → ОТРАЖАТЕЛЬ 01 (вышка) → ДВЕРИ 02. На вышку — кабелем.", "Rein: [%s] grace thread: RELIQUARY 02 → REFLECTOR 01 (tower) → DOOR 02. Up the tower by cable."],
	"obj.z2b": ["Нитку проведено. Овен: літургія РЕЛІКВАРІЮ 02 → 4 кВт для ДВЕРЕЙ 02.", "Нить проведена. Овен: литургия РЕЛИКВАРИЯ 02 → 4 кВт для ДВЕРИ 02.", "Thread linked. Oven: RELIQUARY 02 liturgy → 4 kW for DOOR 02."],
	"obj.z2c": ["ДВЕРІ 02 відчинено. До лікарняного кварталу.", "ДВЕРЬ 02 открыта. К больничному кварталу.", "DOOR 02 open. On to the hospital block."],
	"obj.z3a": ["Стіна уламків. РЕЛІКВАРІЙ 03 витримує лише 16 кВт… Овен: перевантаж його. Відійдіть подалі!", "Стена обломков. РЕЛИКВАРИЙ 03 выдерживает лишь 16 кВт… Овен: перегрузи его. Отойдите подальше!", "A debris wall. RELIQUARY 03 only holds 16 kW… Oven: overload it. Stand back!"],
	"obj.z3b": ["Обоє — до ПІДЙОМНИКА.", "Оба — к ПОДЪЁМНИКУ.", "Both of you — to the LIFT."],
	# ---------------- записки техніка
	"note.title": ["ЗАПИСКА #%d", "ЗАПИСКА #%d", "NOTE #%d"],
	"note.1": ["ТІТКА МАРА: «Рейне, шахта між опорою і контейнерами. Стрибай від стін, як у дитинстві, коли тікав від мене з пиріжками. Або лізь: біг + до стіни».", "ТЁТЯ МАРА: «Рейн, шахта между опорой и контейнерами. Прыгай от стен, как в детстве, когда удирал от меня с пирожками. Или лезь: бег + к стене».", "AUNT MARA: “Rein, the shaft between the pillar and the containers. Wall-jump like when you ran off with my pies as a kid. Or climb: run + into the wall.”"],
	"note.2": ["ЛИСТ ЦЕРКВИ: «Двері 01 — 2 кВт. Релікварій 01 — 1 кВт (0000 0001). Піднесення (зсув уліво на N) множить благодать на 2^N. Слава Незмінному Світлу».", "ПИСЬМО ЦЕРКВИ: «Дверь 01 — 2 кВт. Реликварий 01 — 1 кВт (0000 0001). Вознесение (сдвиг влево на N) умножает благодать на 2^N. Слава Неизменному Свету».", "CHURCH MEMO: “Door 01 — 2 kW. Reliquary 01 — 1 kW (0000 0001). Ascension (shift left by N) multiplies grace by 2^N. Praise the Unchanging Light.”"],
	"note.3": ["«ТИХІ»: «Релікварій 02 ні до чого не під'єднаний. Лазер Сторожі ріже пряму нитку — проведи її через відбивач на вежі. Двері 02 — 4 кВт. На вежу веде кабель».", "«ТИХИЕ»: «Реликварий 02 ни к чему не подключён. Лазер Стражи режет прямую нить — проведи её через отражатель на вышке. Двери 02 — 4 кВт. На вышку ведёт кабель».", "THE QUIET: “Reliquary 02 isn't linked to anything. The Watch laser cuts a straight thread — route it through the reflector on the tower. Door 02 — 4 kW. A cable runs up the tower.”"],
	"note.4": ["РАПОРТ О. ТИША, 10 РОКІВ ТОМУ: «Релікварій 03 — максимум 16 кВт. Фільтр сектора стабільний. Фільтр-об'єкт № 31 скаржиться на сни про лиса зі світла. Списати на перевтому».", "РАПОРТ О. ТИША, 10 ЛЕТ НАЗАД: «Реликварий 03 — максимум 16 кВт. Фильтр сектора стабилен. Фильтр-объект № 31 жалуется на сны о лисе из света. Списать на переутомление».", "REPORT BY O. TYSH, 10 YEARS AGO: “Reliquary 03 — 16 kW max. Sector filter stable. Filter-subject No. 31 complains of dreams about a fox made of light. Write off as fatigue.”"],
	"note.5": ["ЗАПИСКА ЛОВЧОГО: «Лисиця, 12 р., Нижній Хор. Реєстр: дар стабілізації — найвищий. Винагорода ×3. Печатку взяти в Деї. P.S. Що вища ТРИВОГА в кварталі — то більше Сторожі, працюємо тихо»", "ЗАПИСКА ЛОВЧЕГО: «Лисица, 12 л., Нижний Хор. Реестр: дар стабилизации — высший. Награда ×3. Печать взять у Деи. P.S. Чем выше ТРЕВОГА в квартале — тем больше Стражи, работаем тихо»", "A HUNTER'S NOTE: “Vixen, 12, Lower Choir. Registry: stabilization gift — highest. Bounty ×3. Get the seal from Deya. P.S. The higher the district ALERT, the more Watch around — keep it quiet.”"],
	# ---------------- наслідки / погода
	"ev.rain": ["ПОГОДА: ЗЛИВА", "ПОГОДА: ЛИВЕНЬ", "WEATHER: DOWNPOUR"],
	"ev.rain_sub": ["лише візуально — але краще поквапитись", "только визуально — но лучше поторопиться", "visual only — but better hurry"],
	"ev.fog": ["ПОГОДА: ТУМАН", "ПОГОДА: ТУМАН", "WEATHER: FOG"],
	"ev.fog_sub": ["видимість знижено", "видимость снижена", "visibility reduced"],
	"ev.neon": ["ЗБІЙ НЕОНУ", "СБОЙ НЕОНА", "NEON FAILURE"],
	"ev.neon_sub": ["вивіски мерехтять і гаснуть", "вывески мерцают и гаснут", "signs flicker and die"],
	"ev.storm": ["ГРОЗА", "ГРОЗА", "THUNDERSTORM"],
	"ev.storm_sub": ["блискавки б'ють у відкриті ділянки під отворами естакади!", "молнии бьют в открытые участки под проёмами эстакады!", "lightning strikes open areas under the overpass gaps!"],
	"ev.acid": ["КИСЛОТНИЙ ДОЩ", "КИСЛОТНЫЙ ДОЖДЬ", "ACID RAIN"],
	"ev.acid_sub": ["не стійте під відкритим небом!", "не стойте под открытым небом!", "don't stand under the open sky!"],
	"ev.bots": ["ПАТРУЛЬ БЕЗПЕКИ", "ПАТРУЛЬ БЕЗОПАСНОСТИ", "SECURITY PATROL"],
	"ev.bots_sub": ["система вислала ботів-охоронців", "система выслала ботов-охранников", "the system dispatched guard bots"],
	"ev.threat": ["РІВЕНЬ ЗАГРОЗИ ПІДВИЩЕНО", "УРОВЕНЬ УГРОЗЫ ПОВЫШЕН", "THREAT LEVEL RAISED"],
	"ev.threat_sub": ["рівень %d: вороги швидші, перезавантаження довші", "уровень %d: враги быстрее, перезагрузки дольше", "level %d: enemies faster, reboots longer"],
	"ev.glitch": ["ГЛІТЧ РЕАЛЬНОСТІ", "ГЛИТЧ РЕАЛЬНОСТИ", "REALITY GLITCH"],
	"ev.glitch_sub": ["лише візуально", "только визуально", "visual only"],
	"ev.clear": ["Погода прояснилась", "Погода прояснилась", "The weather cleared"],
	"ev.wrong_shift": ["Неправильне значення: тривога +%d", "Неверное значение: тревога +%d", "Wrong value: alert +%d"],
	"ev.lightning_hit": ["вдарила блискавка", "ударила молния", "struck by lightning"],
	"ev.acid_hit": ["кислотний дощ", "кислотный дождь", "acid rain"],
	"ev.bot_hit": ["бот безпеки", "бот безопасности", "security bot"],
}

var lang := "uk"
var _idx := 0


func set_lang(code: String) -> void:
	if code in LANGS:
		lang = code
		_idx = LANGS.find(code)


## Назва об'єкта для показу: "GEN_01" → «ГЕНЕРАТОР 01» / «GENERATOR 01».
func obj(id: String) -> String:
	var parts := id.split("_")
	if parts.size() < 2:
		return id
	match parts[0]:
		"GEN":
			return t("name.gen", [parts[1]])
		"DOOR":
			return t("name.door", [parts[1]])
		"RFL":
			return t("name.rfl", [parts[1]])
		"VEC", "PH", "GRV", "CORE", "PLT", "GATE", "PST", "CON", "SCN":
			return t("name." + parts[0].to_lower(), [parts[1]])
	return id


func kw(v: int) -> String:
	return t("unit.kw", [v])


const STORY := preload("res://scripts/story_text.gd")


func t(key: String, args = null) -> String:
	var row = D.get(key)
	if row == null:
		row = STORY.D.get(key)
	if row == null:
		return key
	var s: String
	if row.size() == 2:   # рядки без російської: [українська, english]
		s = row[1] if LANGS[_idx] == "en" else row[0]
	else:
		s = row[_idx] if _idx < row.size() else row[0]
	if args != null:
		s = s % args
	return s
