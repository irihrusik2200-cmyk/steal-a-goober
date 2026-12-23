import { useState } from "react";

type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary";

interface GooberEntry {
  id: string;
  ru: string;
  rarity: Rarity;
  price: string;
  income: string;
  parts: number;
  bones: number;
}

const GOOBERS: GooberEntry[] = [
  { id: "Bananchik", ru: "Бананчик", rarity: "Common", price: "25", income: "+1/s", parts: 42, bones: 3 },
  { id: "Jelly", ru: "Желейка", rarity: "Common", price: "50", income: "+2/s", parts: 45, bones: 2 },
  { id: "PotatoDude", ru: "Картофель", rarity: "Common", price: "90", income: "+3/s", parts: 50, bones: 5 },
  { id: "MushroomMan", ru: "Грибочек", rarity: "Common", price: "160", income: "+5/s", parts: 48, bones: 5 },
  { id: "SockGoblin", ru: "Носочный гоблин", rarity: "Common", price: "280", income: "+8/s", parts: 68, bones: 3 },
  { id: "PeaKing", ru: "Король Горох", rarity: "Common", price: "450", income: "+12/s", parts: 67, bones: 6 },
  { id: "BubblegumRhino", ru: "Жвачный носорог", rarity: "Uncommon", price: "1.2K", income: "+28/s", parts: 70, bones: 5 },
  { id: "ToastGhost", ru: "Тост-призрак", rarity: "Uncommon", price: "2.2K", income: "+46/s", parts: 35, bones: 7 },
  { id: "CactusCat", ru: "Кактокот", rarity: "Uncommon", price: "3.6K", income: "+70/s", parts: 87, bones: 8 },
  { id: "WaffleSlug", ru: "Вафлитка", rarity: "Uncommon", price: "5.8K", income: "+105/s", parts: 53, bones: 5 },
  { id: "PuddingKnight", ru: "Рыцарь Пудинг", rarity: "Uncommon", price: "9K", income: "+150/s", parts: 75, bones: 5 },
  { id: "DiscoDuck", ru: "Диско-утка", rarity: "Rare", price: "24K", income: "+340/s", parts: 85, bones: 6 },
  { id: "NoodleDragon", ru: "Лапшедракон", rarity: "Rare", price: "42K", income: "+540/s", parts: 92, bones: 9 },
  { id: "MoonHamster", ru: "Лунный хомяк", rarity: "Rare", price: "70K", income: "+820/s", parts: 68, bones: 3 },
  { id: "SodaCyclops", ru: "Газ-циклоп", rarity: "Rare", price: "115K", income: "+1.25K/s", parts: 56, bones: 7 },
  { id: "LaserLlama", ru: "Лазерная лама", rarity: "Epic", price: "340K", income: "+3.2K/s", parts: 75, bones: 5 },
  { id: "KingBublik", ru: "Король Бублик", rarity: "Epic", price: "700K", income: "+6K/s", parts: 113, bones: 5 },
  { id: "VolcanoPenguin", ru: "Вулкан-пингвин", rarity: "Epic", price: "1.3M", income: "+10K/s", parts: 77, bones: 8 },
  { id: "RainbowGoober", ru: "Радужный губер", rarity: "Legendary", price: "5M", income: "+34K/s", parts: 143, bones: 8 },
  { id: "CosmicPotato", ru: "Космо-картошка", rarity: "Legendary", price: "12M", income: "+72K/s", parts: 118, bones: 6 },
];

const RARITY_STYLES: Record<Rarity, string> = {
  Common: "bg-slate-200 text-slate-800 border-slate-400",
  Uncommon: "bg-emerald-100 text-emerald-800 border-emerald-400",
  Rare: "bg-sky-100 text-sky-800 border-sky-400",
  Epic: "bg-purple-100 text-purple-800 border-purple-400",
  Legendary: "bg-amber-100 text-amber-900 border-amber-400",
};

const SCREENSHOTS = [
  { src: "./preview/map_over.png", title: "Панорама острова и 8 тематических баз" },
  { src: "./preview/map_portal.png", title: "Главный портал, кольцевой конвейер и Goober Machine" },
  { src: "./preview/bases_showcase.png", title: "Тематические базы игроков (Candy, Leaf, Frost и книга коллекции)" },
  { src: "./preview/belt.png", title: "Конвейер глазами игрока с подписями (приближённый рендер)" },
  { src: "./preview/phone_hud.png", title: "Интерфейс на телефоне 844×390 (приближённый рендер)" },
  { src: "./preview/settings.png", title: "Настройки графики на телефоне (приближённый рендер)" },
  { src: "./preview/goobers_1.png", title: "3D-модели Goobers: набор 1–8" },
  { src: "./preview/goobers_2.png", title: "3D-модели Goobers: набор 9–16" },
  { src: "./preview/goobers_3.png", title: "3D-модели Goobers: Epic & Legendary (17–20)" },
];

export function App() {
  const [rarityFilter, setRarityFilter] = useState<"All" | Rarity>("All");

  const filtered = GOOBERS.filter((g) => rarityFilter === "All" || g.rarity === rarityFilter);

  return (
    <div className="min-h-screen bg-[#fffaf2] text-[#2c1a54] font-sans">
      <header className="bg-gradient-to-r from-[#7c3aed] via-[#ec4899] to-[#f59e0b] text-white border-b-4 border-[#2c1a54]">
        <div className="max-w-6xl mx-auto px-6 py-10 flex flex-col md:flex-row items-start md:items-center justify-between gap-6">
          <div>
            <span className="inline-block px-3 py-1 rounded-full bg-white/20 text-xs font-bold tracking-wider uppercase mb-3">
              Roblox Studio Place File • проверен автотестами, ждёт теста в Studio
            </span>
            <h1 className="text-4xl md:text-5xl font-black tracking-tight drop-shadow">
              STEAL A GOOBER
            </h1>
            <p className="mt-2 text-white/95 max-w-2xl text-base md:text-lg">
              Полноценная многопользовательская мультяшная Roblox-игра на 8 игроков: кольцевой конвейер, 20 уникальных 3D-существ с анимацией, кража и молоток BONK, щиты и 6 уровней прокачки баз, случайные события, коллекция, Rebirth и DataStore.
            </p>
          </div>
          <div className="flex flex-col items-stretch sm:items-end gap-2 shrink-0">
            <a
              href="./Steal_A_Goober.rbxlx"
              download="Steal_A_Goober.rbxlx"
              className="px-6 py-4 rounded-2xl bg-[#ffd23f] hover:bg-[#ffe066] text-[#2c1a54] font-black text-lg border-4 border-[#2c1a54] shadow-[0_5px_0_#2c1a54] active:translate-y-1 transition text-center"
            >
              Скачать Steal_A_Goober.rbxlx (13 MB)
            </a>
            <span className="text-xs text-white/90 font-mono">
              Путь в проекте: ./Steal_A_Goober.rbxlx
            </span>
          </div>
        </div>
      </header>

      <main className="max-w-6xl mx-auto px-6 py-10 space-y-12">
        {/* Metrics */}
        <section className="grid grid-cols-2 md:grid-cols-4 gap-4">
          {[
            { label: "Узлов DataModel в .rbxlx", value: "12 493", sub: "0 битых ссылок Ref" },
            { label: "3D-моделей Goobers", value: "20 видов", sub: "1 468 деталей + кости Rigs" },
            { label: "Индивидуальных баз", value: "8 тем", sub: "29 наборов BaseLevels" },
            { label: "Сценариев автотестов", value: "106 из 106", sub: "вне Studio, на эмуляторе сервисов" },
          ].map((m) => (
            <div
              key={m.label}
              className="bg-white rounded-2xl p-5 border-3 border-[#2c1a54] shadow-[0_4px_0_#2c1a54]"
            >
              <div className="text-2xl md:text-3xl font-black text-[#7c3aed]">{m.value}</div>
              <div className="text-sm font-bold mt-1">{m.label}</div>
              <div className="text-xs text-slate-500 mt-0.5">{m.sub}</div>
            </div>
          ))}
        </section>

        {/* Renders of the actual 3D geometry inside Steal_A_Goober.rbxlx */}
        <section className="space-y-4">
          <h2 className="text-2xl font-black">3D-карта, базы и существа внутри .rbxlx</h2>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-5">
            {SCREENSHOTS.map((shot) => (
              <figure
                key={shot.src}
                className="bg-white rounded-2xl overflow-hidden border-3 border-[#2c1a54] shadow-[0_4px_0_#2c1a54]"
              >
                <img src={shot.src} alt={shot.title} className="w-full h-64 object-cover bg-sky-100" />
                <figcaption className="px-4 py-3 text-sm font-bold border-t-2 border-slate-100">
                  {shot.title}
                </figcaption>
              </figure>
            ))}
          </div>
        </section>

        {/* All 20 Goobers */}
        <section className="space-y-4">
          <div className="flex flex-wrap items-center justify-between gap-3">
            <h2 className="text-2xl font-black">Все 20 существ (ReplicatedStorage.Assets.Goobers)</h2>
            <div className="flex flex-wrap gap-2">
              {(["All", "Common", "Uncommon", "Rare", "Epic", "Legendary"] as const).map((r) => (
                <button
                  key={r}
                  onClick={() => setRarityFilter(r)}
                  className={`px-3 py-1.5 rounded-xl text-xs font-extrabold border-2 border-[#2c1a54] transition ${
                    rarityFilter === r ? "bg-[#7c3aed] text-white" : "bg-white hover:bg-purple-50"
                  }`}
                >
                  {r}
                </button>
              ))}
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
            {filtered.map((g, idx) => (
              <div
                key={g.id}
                className="bg-white rounded-xl p-4 border-2 border-[#2c1a54] flex flex-col justify-between gap-2"
              >
                <div className="flex items-start justify-between gap-2">
                  <div>
                    <div className="font-black text-base">
                      {idx + 1}. {g.id}
                    </div>
                    <div className="text-xs text-slate-500 font-semibold">{g.ru}</div>
                  </div>
                  <span
                    className={`px-2 py-0.5 text-[11px] font-extrabold rounded-full border ${RARITY_STYLES[g.rarity]}`}
                  >
                    {g.rarity}
                  </span>
                </div>
                <div className="flex items-center justify-between text-xs pt-2 border-t border-slate-100 font-bold">
                  <span className="text-amber-700">Цена: {g.price}</span>
                  <span className="text-emerald-700">Доход: {g.income}</span>
                  <span className="text-slate-500">{g.parts} ч.</span>
                </div>
              </div>
            ))}
          </div>
        </section>

        <section className="grid grid-cols-1 md:grid-cols-2 gap-6">
          <div className="bg-white rounded-2xl p-6 border-3 border-[#2c1a54] shadow-[0_4px_0_#2c1a54] space-y-3">
            <h2 className="text-xl font-black">Что исправил последний аудит</h2>
            <ul className="list-disc list-inside space-y-2 text-sm leading-relaxed">
              <li>Два Studio-сервера больше не могут перехватить профиль друг друга.</li>
              <li>Занятый профиль: понятный отказ во входе. Сбой DataStore: временный визит без записи.</li>
              <li>Сбой в любой точке кражи оставляет существу ровно одного владельца (294 позиции проверены).</li>
              <li>Сбой при выходе игрока больше не запирает профиль на 10 минут.</li>
              <li>На телефоне при 60 кадрах/с анимации двигают на 59–63% меньше деталей, модели не изменены.</li>
              <li>Отдельные настройки: «Меньше деталей», «Частицы и свет», «Тени».</li>
            </ul>
          </div>
          <div className="bg-white rounded-2xl p-6 border-3 border-[#2c1a54] shadow-[0_4px_0_#2c1a54] space-y-3">
            <h2 className="text-xl font-black">Что ещё нужно проверить вручную</h2>
            <ul className="list-disc list-inside space-y-2 text-sm leading-relaxed">
              <li>Открытие файла и запуск в Roblox Studio.</li>
              <li>Start Server с двумя и более клиентами: физика, сеть, щиты.</li>
              <li>Настоящий DataStore опубликованной игры.</li>
              <li>Частота кадров и память на реальном слабом телефоне.</li>
            </ul>
          </div>
        </section>

        {/* Launch & DataStore Guide */}
        <section className="grid grid-cols-1 md:grid-cols-2 gap-6">
          <div className="bg-white rounded-2xl p-6 border-3 border-[#2c1a54] shadow-[0_4px_0_#2c1a54] space-y-3">
            <h3 className="text-xl font-black">Запуск в Roblox Studio</h3>
            <ol className="list-decimal list-inside space-y-2 text-sm leading-relaxed">
              <li>
                Откройте файл <code className="font-mono bg-purple-50 px-1.5 py-0.5 rounded">Steal_A_Goober.rbxlx</code> двойным кликом или через <strong>File → Open from File...</strong> в Roblox Studio.
              </li>
              <li>
                Нажмите <strong>Play (F5)</strong> для одиночного теста (на соседней базе автоматически поселится дружелюбный бот <em>Professor Goop</em>, у которого можно сразу протестировать кражу).
              </li>
              <li>
                Для проверки мультиплеера откройте вкладку <strong>Test → Clients and Servers → 2 Players → Start</strong>.
              </li>
              <li>
                В окне <strong>Settings (Настройки)</strong> только внутри Studio доступна панель быстрых тестов (+Coins, Legendary на конвейер, запуск событий Rainbow Hour / Crazy Conveyor / Food Rain).
              </li>
            </ol>
          </div>

          <div className="bg-white rounded-2xl p-6 border-3 border-[#2c1a54] shadow-[0_4px_0_#2c1a54] space-y-3">
            <h3 className="text-xl font-black">Настройка сохранения DataStore и сборка</h3>
            <ul className="list-disc list-inside space-y-2 text-sm leading-relaxed">
              <li>
                Чтобы включить постоянное облачное сохранение в Studio: опубликуйте плейс (<strong>File → Publish to Roblox</strong>) и включите <strong>Game Settings → Security → Enable Studio Access to API Services</strong>.
              </li>
              <li>
                Если DataStore не включён (локальный неопубликованный файл), <code className="font-mono bg-purple-50 px-1 rounded">DataService</code> автоматически запускает безопасный временный режим без ошибок.
              </li>
              <li>
                Повторная сборка из исходников при необходимости:{" "}
                <code className="font-mono bg-slate-100 px-1.5 py-0.5 rounded">node game/build/build.mjs</code> (использует <code className="font-mono">default.project.json</code> + Rojo).
              </li>
            </ul>
          </div>
        </section>
      </main>
    </div>
  );
}

export default App;
