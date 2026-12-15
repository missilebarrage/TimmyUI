// Reads what Wowhead's WoW: Forever "Best in Slot" guides pick into the lines of guides.txt. Their pages are
// built in the browser, so this runs there, on each guide's page
// (https://www.wowhead.com/forever/guide/classes/<class>/<spec>/bis-gear; druid/feral has bis-gear-dps and
// bis-gear-tank):
//
//   1. Open the page, paste this file into the browser's console and run   await readGuide()
//      (it opens each tab, as the gear sets only draw once they are in view). What it read is kept in the
//      tab's session storage, so go on to the next guide in the same tab.
//   2. After the last one, run   copy(dumpGuides())   and save it as tools/bis/guides.txt.
//   3. python3 -I tools/bis.py --names --write   says what changed shape (a new set's name, a new rank) and
//      rewrites TimmyUI/Bis/Data.lua.
//
// Only item IDs, inventory slots, tab names and ranks are kept, with the guide's author and date.

const STORE = "bisGuides";
const wait = (ms) => new Promise((done) => setTimeout(done, ms));
const words = (text) => (text || "").trim().replace(/\s+/g, " ");

// The page is built a moment after it loads: until the number of tables stands still.
async function body() {
  let before = -1;
  for (let still = 0, tries = 0; still < 2 && tries < 20; tries++) {
    await wait(500);
    const tables = document.querySelectorAll("#guide-body table").length;
    still = tables > 0 && tables === before ? still + 1 : 0;
    before = tables;
  }
  return document.querySelector("#guide-body");
}

// The tabs around `node`, the outermost first: each tab's panel and its button.
function tabsOf(node, root) {
  const tabs = [];
  for (let panel = node.parentElement; panel && panel !== root; panel = panel.parentElement) {
    if (!panel.id.startsWith("tab-")) continue;
    const panels = [...panel.parentElement.children].filter((each) => each.id.startsWith("tab-"));
    const buttons = [...panel.parentElement.parentElement.querySelectorAll("button")].filter(
      (each) => !panel.parentElement.contains(each),
    );
    tabs.unshift({ panel, button: buttons[panels.indexOf(panel)] });
  }
  return tabs;
}

// The heading `node` is under.
function headingOf(node, root) {
  const before = [...root.querySelectorAll("h2, h3, h4")].filter(
    (each) => each.compareDocumentPosition(node) & Node.DOCUMENT_POSITION_FOLLOWING,
  );
  return before.length ? words(before[before.length - 1].textContent) : "";
}

// A ranking's item cell: an item's ID, or its text with {ID} for each item and {item-set-ID} for a set.
function cellText(cell) {
  const copy = cell.cloneNode(true);
  copy.querySelectorAll("script, style, noscript").forEach((each) => each.remove());
  copy.querySelectorAll("br").forEach((each) => each.replaceWith(" / "));
  copy.querySelectorAll("a[href]").forEach((link) => {
    const found = link.getAttribute("href").match(/\/([a-z-]+)=(\d+)/);
    if (!found) link.replaceWith(words(link.textContent));
    else link.replaceWith(found[1] === "item" ? `{${found[2]}}` : `{${found[1]}-${found[2]}}`);
  });
  const text = words(copy.textContent);
  const alone = text.match(/^\{(\d+)\}( \/ \+[\d.]+% Hit)?( \/ Set: \{item-set-\d+\})?$/);
  return alone ? alone[1] : text;
}

async function readGuide() {
  const root = await body();
  if (!root) return "no guide on this page";
  const guide = { author: "", changed: "", sets: [], ranks: [] };
  for (const script of document.querySelectorAll('script[type="application/ld+json"]')) {
    const data = JSON.parse(script.textContent);
    for (const each of [].concat(data["@graph"] || data)) {
      if (each.dateModified) guide.changed = each.dateModified.slice(0, 10);
      if (each.author) guide.author = [].concat(each.author).map((author) => author.name).join(", ");
    }
  }
  // The sets: gear planners, which draw once they are in view.
  for (const planner of root.querySelectorAll(".gear-planner-markup")) {
    const tabs = tabsOf(planner, root);
    for (const tab of tabs) {
      if (planner.offsetParent === null && tab.button) {
        tab.button.click();
        await wait(300);
      }
    }
    planner.scrollIntoView({ block: "center" });
    for (let tries = 0; tries < 24 && !planner.querySelector("a.wow-gear-slot-name"); tries++) await wait(500);
    await wait(400);
    const items = [];
    for (const slot of planner.querySelectorAll(".wow-gear-slot[data-slot-id]")) {
      const link = slot.querySelector("a.wow-gear-slot-name");
      const item = link && link.getAttribute("href").match(/item=(\d+)/);
      if (item) items.push(`${slot.dataset.slotId}=${item[1]}`);
    }
    const name = tabs.map((tab) => words(tab.button && tab.button.textContent)).join(">");
    guide.sets.push(`G|${name || "~" + headingOf(planner, root)}|${items.join(";")}`);
  }
  // The rankings: tables of Rank, Item and Source.
  for (const table of root.querySelectorAll("table")) {
    const [head, ...rows] = [...table.rows].map((row) => [...row.cells]);
    const titles = (head || []).map((cell) => words(cell.textContent));
    if (titles[0] !== "Rank" || titles[1] !== "Item") continue;
    const heading = headingOf(table, root).replace(/^Best in Slot /i, "").replace(/ (for|in) .*$/i, "").slice(0, 40);
    const tab = tabsOf(table, root).map((each) => each.panel.id.slice(4)).join(">");
    guide.ranks.push({ heading, tab, rows: rows.map((cells) => [cellText(cells[0]), cellText(cells[1])]) });
  }
  const all = JSON.parse(sessionStorage.getItem(STORE) || "{}");
  const key = location.pathname.replace("/forever/guide/classes/", "").replace("/bis-gear", "");
  all[key] = guide;
  sessionStorage.setItem(STORE, JSON.stringify(all));
  return `${key}: ${guide.sets.length} sets, ${guide.ranks.length} rankings; ${Object.keys(all).length} guides read`;
}

function dumpGuides() {
  const all = JSON.parse(sessionStorage.getItem(STORE) || "{}");
  const labels = [];
  const number = (rank) => {
    if (!labels.includes(rank)) labels.push(rank);
    return labels.indexOf(rank);
  };
  const today = new Date().toISOString().slice(0, 10);
  const out = [
    `# Wowhead's WoW: Forever "Best in Slot" guides, read ${today} (www.wowhead.com/forever/guide/classes/<class>/`,
    "# <spec>/bis-gear): which items each one picks, not its text. read_guides.js wrote this, tools/bis.py reads it.",
    "#   P|class/spec|author|last changed",
    '#   G|the set\'s tab|inventory slot=item ID;... ("~": a guide with one set and no tabs; its heading)',
    "#   R|the slot's heading|tab|rank.item;... (rank: a number into the Q line; {..}: more than an item ID)",
    "#   Q|the ranks' texts, from 0",
  ];
  for (const [key, guide] of Object.entries(all)) {
    out.push(`P|${key}|${guide.author}|${guide.changed}`, ...guide.sets);
    for (const { heading, tab, rows } of guide.ranks) {
      out.push(`R|${heading}|${tab}|${rows.map(([rank, item]) => `${number(rank)}.${item}`).join(";")}`);
    }
  }
  out.push(`Q|${labels.join("|")}`);
  return out.join("\n") + "\n";
}
