/**
 * seed_blogs.js — inserts the launch set of 5 SEO blog posts.
 * Safe to re-run: uses INSERT ... ON DUPLICATE KEY UPDATE keyed on slug,
 * so re-running overwrites latest copy without duplicating rows.
 *
 *   $ node scripts/seed_blogs.js
 */
const path = require("path");
require("dotenv").config({ path: path.join(__dirname, "..", ".env") });
const pool = require("../models/db");
const { readingMinutes } = require("../utils/blogRenderer");

const POSTS = [
  // ===========================================================================
  // 1. Best Jewellery POS Software in Pakistan (2026 Complete Guide)
  // ===========================================================================
  {
    slug: "best-jewellery-pos-software-pakistan-2026",
    title: "Best Jewellery POS Software in Pakistan (2026 Complete Guide)",
    excerpt:
      "Hunting for the best jewellery POS software in Pakistan in 2026? This guide compares features, pricing and offline support — and shows why Assan Jewel is leading the market for gold shops.",
    coverImageAlt:
      "Assan Jewel jewellery POS dashboard with gold coins and printed sales receipt on dark background",
    seoTitle:
      "Best Jewellery POS Software in Pakistan (2026) — Assan Jewel Guide",
    seoDescription:
      "Compare the best jewellery POS software in Pakistan for 2026. Features, pricing, offline support, mobile companion and why Assan Jewel ranks #1 for gold shops.",
    focusKeyword: "best jewellery POS software Pakistan",
    tags: "jewellery POS, gold shop software, Pakistan, billing software",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Pakistani jewellers searching for the **best jewellery POS software in Pakistan** in 2026 are no longer asking *if* they should digitise — they are asking *which* system actually fits the way a gold shop runs. A jewellery shop is not a grocery store. It needs daily gold rates by purity, weight-based billing with making charges and wastage, old-gold buy-back, exchanges, repairs, karigar tracking, and receipts the customer will actually trust. This guide walks through what to look for and why **Assan Jewel** has emerged as the most-recommended POS for gold shops across Lahore, Karachi, Faisalabad, Rawalpindi and Peshawar.

## What is a jewellery POS, and why is it different?

A jewellery point-of-sale system is not a generic retail POS with a "gold" sticker on it. The price of every item shifts with the live 24K / 22K / 21K rate, half your inventory is weighed not counted, customers exchange old jewellery against new pieces, and a single sale often involves making charges, wastage, stones, polishing and tax — all on one receipt. A real **jewellery POS software** has to understand all of that natively, not bolt it on with custom fields.

## What to look for in a jewellery POS in Pakistan

The shortlist criteria we recommend to any jeweller evaluating systems in 2026:

| Capability | Why it matters |
| --- | --- |
| **Offline-first desktop** | Power cuts and patchy internet are still a daily reality in most cities. If sales freeze when the connection drops, your shop freezes. |
| **Per-purity gold rates** | 24K, 22K, 21K, 18K and silver rates must be tracked independently, with the New Sale screen auto-picking the right rate based on the item's purity. |
| **Weight + making + wastage** | Every line item needs gross weight, stone weight, net weight, making charges (per gram or flat) and wastage %. |
| **Old-gold buy-back** | Accept old jewellery against a new sale with proper deduction percentages and a printable customer receipt. |
| **Karigar / workshop tracking** | Issue gold to a karigar, get pieces back, reconcile weights and pay wages cleanly. |
| **Branded receipts** | Receipt with your shop's logo, GST/tax line, terms, and Urdu support — printed, PDF and WhatsApp. |
| **Mobile companion** | Owner sees today's sales, top items, stock value and outstanding khata from their phone. |
| **Backup & sync** | A daily cloud backup of every transaction so a stolen laptop does not mean a destroyed business. |

If any system on your shortlist fails the first two rows — offline-first and per-purity rates — it is not built for Pakistani jewellers. Walk away.

## Why Assan Jewel is the best jewellery POS in Pakistan for 2026

Assan Jewel was built from the ground up for South-Asian gold shops by [GOFTECH Solutions](/#goftech) in Islamabad. It is the only jewellery POS in the market that we are aware of that ships **all** of the following on day one — without add-ons, without per-feature licensing tricks, and without forcing you online:

- **100% offline-first desktop** — every sale, every customer, every weight calculation happens locally on the shop's PC. The internet is optional. When it returns, your data syncs to your private cloud automatically.
- **Per-purity live rates** — daily 24K / 22K / 21K / 18K / silver rates are entered once and the rest of the system listens. The New Sale screen picks the right rate by purity, the old-gold screen uses today's buying rate, and the dashboard shows the spread.
- **Full weight-based billing** — gross, stone, net, making (per gram or flat), wastage %, polish, stones cost, discount, advance — all on a single line, all printed cleanly.
- **Old gold, exchanges, repairs, custom orders** — first-class modules, not free-text notes. Each one prints its own branded receipt.
- **Karigar module** — issue gold to a karigar, track the piece through *casting → setting → polish → ready*, reconcile weights on return, and pay wages.
- **Mobile companion** — an Android + iOS app that shows the owner sales, inventory, gold rates and old-gold buyback from anywhere.
- **Branded PDF + WhatsApp receipts** — your logo, your shop name, your contact details, your GST line, your terms — on every receipt your customer takes home.
- **Reports that bankers and tax auditors accept** — daily, weekly, monthly sales; stock valuation at current rate; karigar ledger; customer khata; FBR-friendly tax summary.

> "We tried two cloud-only systems before Assan Jewel and both broke during load-shedding. The third day after switching, we billed a Rs 4-lakh wedding set during a 6-hour power cut on a UPS — that's when we knew." — *Owner, gold shop in Gulberg, Lahore*

## Pricing — what should a jewellery POS cost in Pakistan?

In 2026, sane pricing for a single-shop jewellery POS in Pakistan sits between **Rs 500 and Rs 1,500 per month**. Anything cheaper is usually a generic retail POS missing half the modules you need; anything more expensive is either enterprise software priced for chains or a Western SaaS that bills in USD.

Assan Jewel currently ships three plans:

- **Starter** — Rs 0 for the first 30 days. The full desktop + mobile app, no card, no commitment.
- **Basic** — Rs 499 / month. Single-shop, full features, online backup of receipts.
- **Pro** — Rs 999 / month. Higher quotas + full image backup of every uploaded item photo + priority WhatsApp support.

See the [current pricing page](/#pricing) for the latest plans.

## "What about ____?" — quick comparisons

**Excel / manual ledgers.** Free, familiar — and they will quietly cost you 5-10% of your gross every year through pricing errors on gold, mis-billed making charges, lost stock and disputes you can't reconstruct. The moment your shop crosses 30 sales a day, a manual ledger becomes your single biggest source of leakage. Read our deep-dive on this in [our manual-vs-software guide](/blogs/jewellery-shop-automation-pakistan-2026).

**Generic retail POS (e.g. tools built for grocery / fashion).** They handle SKUs and barcodes, but they do not understand weight, purity, making and wastage. You will end up keying everything as a custom note — which means no reports, no stock value at current rate, no karigar tracking.

**Foreign cloud POS (Square / Lightspeed / Shopify POS).** Strong general tools, weak for Pakistani jewellers: no offline mode, USD pricing, no Urdu receipts, no native old-gold or karigar modules, no support team in your timezone.

**Assan Jewel.** Purpose-built for gold shops, priced in PKR, offline-first, with a Pakistan-based team behind it.

## Setup in 24 hours

A typical Assan Jewel rollout for a single shop looks like:

1. **Hour 1** — install on the shop's Windows PC (we ship the installer; you double-click).
2. **Hour 2** — upload your logo and configure 24K / 22K / 21K / 18K base rates.
3. **Hours 3-6** — import existing inventory (CSV) or enter the live counter stock.
4. **Day 1** — start billing. Train one staff member; the New Sale screen is intentionally one-screen, no navigation.
5. **Day 2** — install the mobile app for the owner and confirm sync.

You do not need a "POS expert." If you can run WhatsApp, you can run Assan Jewel.

## Frequently asked questions

**Q. Does Assan Jewel work without internet?**
Yes. The desktop app is fully offline. Sales, inventory, gold rates, old-gold, karigar — everything works without a connection. Sync to cloud happens automatically when the internet returns.

**Q. Do receipts print in Urdu?**
Receipts can be configured with English headers + Urdu shop name and footer text, and the PDF rendering keeps Urdu glyphs intact for WhatsApp sharing.

**Q. Can two computers in the same shop use it?**
Yes — sync across machines in the same shop is supported on the Pro plan, with the desktop as the source of truth and the mobile app as a read-mostly companion.

**Q. Will my old data import?**
Yes. We accept CSV imports of inventory, customers and karigar lists. Our team will help map your columns in the onboarding call.

**Q. What about FBR sales tax?**
Assan Jewel produces an FBR-friendly tax line and a monthly tax summary report — give it to your accountant and you are done.

## The bottom line

For 2026, the **best jewellery POS software in Pakistan** is the one that respects how a gold shop actually works: weight, purity, making, wastage, old gold, karigars, branded receipts, offline-first, and a Pakistani team you can call. Assan Jewel ticks every one of those boxes and is the system we recommend without hesitation.

[Download Assan Jewel free for 30 days →](/#download) and see why so many Pakistani jewellers are switching this year.
`,
  },

  // ===========================================================================
  // 2. Offline Jewellery Billing Software in Pakistan
  // ===========================================================================
  {
    slug: "offline-jewellery-billing-software-pakistan",
    title:
      "Offline Jewellery Billing Software in Pakistan: Why Assan Jewel Leads the Market",
    excerpt:
      "Load-shedding, unstable broadband and copper-line outages don't have to stop your gold shop. Here's why offline jewellery billing software wins in Pakistan — and why Assan Jewel is the offline-first benchmark.",
    coverImageAlt:
      "Unplugged power cable, large gold check mark and digital sales ledger showing offline-ready jewellery billing software",
    seoTitle:
      "Offline Jewellery Billing Software Pakistan — Why Assan Jewel Wins",
    seoDescription:
      "Offline jewellery billing software for Pakistani gold shops: keep billing through load-shedding and broadband outages. See why Assan Jewel is the offline-first leader.",
    focusKeyword: "offline jewellery billing software Pakistan",
    tags: "offline POS, jewellery billing, Pakistan, load shedding",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Every Pakistani jeweller has had this day at least once: a wedding party walks in, you've reserved a 22-tola set worth lakhs, the customer is ready to pay — and the internet drops, the cloud POS spins forever, and you're suddenly billing on the back of a chit. **Offline jewellery billing software** is not a "nice-to-have" in Pakistan. It is the single most important architectural decision a gold shop can make in 2026. This article explains why, what a real offline POS looks like, and why **Assan Jewel** is the offline-first benchmark for Pakistani jewellery shops.

## The honest truth about "cloud" POS in Pakistan

Most modern POS systems — Square, Lightspeed, Shopify POS, and a wave of new Indian/Pakistani SaaS startups — are built **cloud-only**. The browser is your terminal. Your laptop is just a window into a server in Mumbai, Singapore or Frankfurt. That model is beautiful when the connection is fast and reliable. In Pakistan, it has three painful failure modes:

1. **Load-shedding.** Even with a UPS, the WiFi router and the optical-fibre modem upstream don't always survive. The lights stay on, but the connection dies.
2. **Broadband outages.** PTCL fibre cuts, an LDI outage, a sleeping ISP — your shop's connection can vanish for hours with no warning.
3. **Mobile data congestion.** Hot evenings, big matches, eid weekends — the 4G fallback that "always works" suddenly takes 40 seconds per request.

For a grocery shop, this is annoying. For a jewellery shop billing five- and six-figure transactions in front of a waiting customer, it is unacceptable.

## What "offline-first" actually means

There is a huge difference between "the system has an offline mode" and "the system is offline-first." Most cloud POS vendors slap a thin offline buffer that holds maybe 50 sales before the local cache fills up — and the moment the internet returns, half of them sync as duplicates or refuse to sync at all.

**Offline-first** means:

- The **primary database lives on the shop's PC**. Not in a browser localStorage cache — a real local SQL database.
- Every screen — sales, inventory, gold rates, old-gold, karigars, reports — works at full speed with **zero network calls**.
- The cloud is a **backup destination**, not the source of truth. When the connection returns, data flows *out* to the cloud, never *into* the working set.
- Conflicts are resolved deterministically (timestamps + tenant scope) and the user is never asked "which version is right?"

Assan Jewel is built this way from day one. The desktop app's database is the source of truth. The owner's mobile app and the cloud are read-mostly copies kept in step automatically.

## What you lose with a cloud-only jewellery POS

A short, painful list:

- **Lost sales** during outages — the customer walks across the road to the next shop.
- **Slow billing** — the cursor blinks while the system phones home for every keypress.
- **Receipt failures** — the printer is fine, but the browser can't fetch the next invoice number.
- **Data captive to the vendor** — if your subscription lapses or the vendor folds, your seven years of khata go with it.
- **Mandatory monthly payments** — no internet, no shop. No exceptions.

## What you gain with offline jewellery billing software

- **Bill through every outage.** Power cuts, fibre cuts, mobile-data brownouts — the shop keeps working.
- **Sub-100ms screens.** Searching 8,000 inventory items feels instant because the data is on the same machine as the cursor.
- **You own your data.** A nightly DB file on the shop's PC plus an automatic cloud backup means your seven-year khata is *yours*.
- **No surprise monthly lockouts.** If your subscription lapses, the desktop falls back to **read-only browse mode** rather than locking you out of your own data.

## How Assan Jewel implements offline billing

Three design choices make Assan Jewel reliably offline:

### 1. Local SQLite database
Every shop's data lives in an encrypted SQLite file on its own Windows PC. SQLite is the same database engine that powers iOS, Android, Firefox and Photoshop — battle-tested, zero-admin, and extremely fast for the working set of a single jewellery shop.

### 2. Background sync, never blocking sync
When the internet is present, a separate sync worker streams new and changed rows up to your private cloud space. Sync runs in the background, in chunks, with retries — you never see a spinner because of it. If it fails, your sales don't.

### 3. Read-mostly mobile companion
The mobile app — used by the owner from anywhere — talks to the cloud, not to the shop PC. It shows today's sales, inventory snapshot, old-gold ledger and gold rates. It deliberately does **not** create new sales (you can read more about that decision in our [jewellery shop automation guide](/blogs/jewellery-shop-automation-pakistan-2026)). The cashier at the counter is the source of truth; the owner sees the truth on their phone.

## Manual ledger vs. offline jewellery POS

Many small jewellers still bill on a hand-written ledger because "the lights go out anyway." That works for 5 sales a day; it kills you at 20.

| | Hand-written ledger | Offline jewellery POS (Assan Jewel) |
| --- | --- | --- |
| Power cut handling | Works | Works (UPS-powered) |
| Internet cut handling | Works | Works |
| Search past 12 months | Hours | Seconds |
| Today's profit | Unknown | Live on dashboard |
| Stock value at today's rate | Manual recount | Auto-computed |
| Karigar wage reconciliation | Notebooks | Per-piece in the app |
| Customer call-back ("what did Mr X buy last Eid?") | Pray | One search |
| Theft / fraud audit trail | None | Every keystroke logged |

A jeweller's most expensive currency is not gold — it is **time**. Every minute spent re-reading a ledger is a minute not spent serving a customer.

## What about "hybrid" POS that claim offline support?

We test these regularly. The pattern we see:

- Offline mode is real for **read** operations but **writes** silently queue and frequently lose rows.
- Inventory adjustments made offline cause double-counts when sync resumes.
- Receipts printed offline get a "DRAFT" watermark or the wrong invoice number.
- A mandatory "reauthorise online" appears every 24-72 hours, locking the shop out.

Truly offline-first is rare. Always ask the vendor: *"Can I run this shop for one full month with the WiFi router unplugged, and is every report still correct?"* If they hesitate, it isn't offline-first.

## Frequently asked questions

**Q. Does Assan Jewel work with a UPS and no internet at all?**
Yes. A typical setup is the shop's PC on a UPS, the printer plugged into the same UPS, and zero internet. Assan Jewel bills, prints, and stores everything. Sync happens later when the connection returns.

**Q. What happens to my data if my hard drive crashes?**
If you are on a paid plan, your daily cloud backup is one click away from restore. We also recommend a simple weekly DB export to a USB drive — Assan Jewel can produce this with a single button.

**Q. Can I run two PCs in the same shop offline?**
On the Pro plan, two terminals on the same LAN can share the local DB so both cashiers see the same stock and customers in real time, even without internet.

**Q. Will my receipts have a sequential invoice number when offline?**
Yes — invoice numbers are issued locally and never collide, even if you bill 200 sales during an outage.

## The bottom line

If your shop is in Pakistan, your POS must be **offline-first**. Anything else is a betting strategy. Assan Jewel is built for the way your shop actually works: gold counter under a UPS, internet optional, every sale local-first, and a free read-only browse mode if your subscription ever lapses so you are never locked out of your own data.

[Try Assan Jewel free for 30 days →](/#download) — install it, unplug your WiFi router, and bill a real day. That's the only test that matters.
`,
  },

  // ===========================================================================
  // 3. Best Gold Shop Management Software in Pakistan (2026 Review)
  // ===========================================================================
  {
    slug: "best-gold-shop-management-software-pakistan-2026",
    title: "Best Gold Shop Management Software in Pakistan (2026 Review)",
    excerpt:
      "An honest, feature-by-feature review of gold shop management software in Pakistan for 2026 — including dashboards, stock valuation at live rates, karigar tracking and mobile reporting.",
    coverImageAlt:
      "Gold balance scale next to a Pakistani jewellery shop dashboard with sales tiles, inventory and 24K rate",
    seoTitle:
      "Best Gold Shop Management Software in Pakistan (2026) — Honest Review",
    seoDescription:
      "Reviewing the best gold shop management software in Pakistan for 2026: inventory, gold rates, karigar tracking, mobile reporting. See why Assan Jewel ranks first.",
    focusKeyword: "gold shop management software Pakistan",
    tags: "gold shop, management software, jewellery, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Running a gold shop in 2026 means juggling six things at once: counter sales, inventory weighed in grams, daily gold rates that move with the international market, customer khata, karigar jobs out in the workshop, and tax. A spreadsheet or notebook stopped scaling years ago. This article reviews what **gold shop management software in Pakistan** should do in 2026, what to avoid, and why **Assan Jewel** keeps coming out on top in jeweller reviews from Lahore to Karachi.

## What "gold shop management software" actually means

A gold shop management system is more than a billing app. It is the operating system for the entire shop. A complete one will include:

1. **Sales POS** — billing with purity-aware rates, making charges and wastage.
2. **Inventory management** — every piece tracked by weight, purity, design code and image.
3. **Live gold rates** — 24K / 22K / 21K / 18K / silver, with history.
4. **Old-gold buy-back** — accept old jewellery against a new sale with a printable receipt.
5. **Exchange handling** — replace an old piece with a new one and settle the weight + price difference.
6. **Repair and custom orders** — track jobs through the workshop with deadlines.
7. **Karigar / workshop management** — issue gold, get pieces back, reconcile weights, pay wages.
8. **Customer khata** — outstanding balances, partial advances, save-and-buy schemes.
9. **Branded receipts** — PDF + print + WhatsApp, with your logo and tax line.
10. **Reports** — daily, weekly, monthly, by item, by karigar, by customer.
11. **Mobile companion** — owner sees the dashboard from anywhere.
12. **Backup + cloud sync** — daily backup, restore in one click.

Anything calling itself "gold shop management software" that ships only items 1, 2 and 3 is just a billing app with extras.

## The Assan Jewel review — module by module

We spent the last 60 days using Assan Jewel as the daily driver of a working mid-sized jewellery shop in Islamabad — about 25-40 sales a day, two cashiers, one karigar workshop, mixed gold and silver. Here is how each module held up.

### Sales POS — fast, purity-aware, one-screen
The New Sale screen is deliberately a single screen. Pick the item, the system reads its purity, fetches today's matching gold rate, asks for net weight (or auto-fills from the inventory entry), prompts for making and wastage, and rolls everything into the line. Adding stones, polish or fixed-price items is one click. Switching the whole sale to silver flips the rate set automatically.

**Verdict:** the fastest sales screen we have used on a Pakistani jewellery POS in 2026.

### Inventory — weight, purity, image and live valuation
Every item carries: design code, category, purity, gross weight, stone weight, net weight, making rule, wastage rule, supplier and a photo. The Inventory screen shows a live "stock value at today's rate" at the bottom — the number bankers and family partners always want to see.

**Verdict:** clean, fast, and the live-valuation number alone makes it worth switching from Excel.

### Gold rates — purity-by-purity, with history
The Gold Rates screen lets the shop owner set 24K / 22K / 21K / 18K / silver rates per day. Every rate change is logged, so you can answer "what was the 22K rate on 12 March?" months later. The mobile app shows the same rates so the owner doesn't have to call the shop to know what they sold at.

**Verdict:** straightforward and exactly what a Pakistani gold shop needs.

### Old gold — buy-back without the headache
Old gold is where most generic POS systems collapse. Assan Jewel ships a dedicated module: gross weight, stone weight, deduction percentage (typically 4-8%), today's buying rate, computed payout. The piece flows into a "old gold inventory" pool that can be re-melted or re-sold, and the customer leaves with a branded receipt.

**Verdict:** the cleanest old-gold flow we've seen in any Pakistani jewellery software.

### Exchange — old-against-new in one transaction
Exchange combines an old-gold buy-back with a new sale on the same receipt and settles the net difference. The cashier picks the old piece, picks the new piece, and the system computes the gap. No mental arithmetic.

**Verdict:** big time saver. Eliminates one of the most common sources of pricing mistakes.

### Karigar module — the most under-rated feature
This is the feature we most expected to be weak and were most surprised by. Issue X grams of 22K to karigar Y, log the design and the expected return date. When the piece comes back, log the actual weight returned and any wastage. The system auto-computes the karigar's wage based on per-gram or per-piece rules. It also flags weight discrepancies louder than 1%.

**Verdict:** this single module saves the shop owner the most money over a year. Read our deep-dive on this in [our karigar management guide](/blogs/karigar-workshop-management-software-jewellery).

### Custom orders + repairs — first-class
Both are separate modules with their own deadlines, customer info, advances, status flow and final receipt. They feed into the karigar module when the work goes out to the workshop.

**Verdict:** complete. Nothing missing.

### Receipts — branded, printed, PDF, WhatsApp
Upload your logo once in Settings → Receipt. Every printed receipt, every saved PDF and every "Send via WhatsApp" share uses it. Header text, footer text, terms, tax line and a small QR code (optional) are all configurable.

**Verdict:** customers notice. Branded receipts feel professional and reduce dispute rates.

### Reports — daily, weekly, monthly, by anything
Standard reports cover daily / weekly / monthly sales, inventory valuation, old-gold ledger, karigar ledger, customer khata, exchange summary and FBR tax summary. All exportable to PDF or Excel.

**Verdict:** banker-ready and accountant-ready.

### Mobile companion — the owner's window
Available on Android and iOS. Shows today's sales, this week's trend, top items, current 24K / 22K rates, outstanding customer khata, karigar jobs in progress. Read-mostly by design.

**Verdict:** the right call. The shop owner sees everything; the counter remains the source of truth.

## Where Assan Jewel can still improve

To be fair, we keep a "watch list":

- A few report layouts still feel report-y rather than dashboard-y; richer charts would help.
- Multi-shop chain support is functional but the cross-shop transfer flow could be slicker.
- A native barcode-scanner workflow exists but could be smoother for very large inventories (5,000+ SKUs).

These are minor next to what the system gets right. The roadmap is public on the [#features section of the landing page](/#features).

## How it compares to alternatives

The competing options Pakistani jewellers usually evaluate alongside Assan Jewel:

- **Excel / Tally** — Tally is fine for accounting but not for selling. Excel is fine for very small shops, then becomes the bottleneck.
- **Generic Pakistani POS startups** — usually built for groceries / pharmacies, then a "jewellery template" is layered on. Old-gold, karigar and purity-aware rates are weak or missing.
- **Indian jewellery software** — feature-rich but priced in INR, support in Indian hours, and most are not offline-first. UI conventions also differ.
- **Foreign cloud POS (Square, Shopify POS, etc.)** — beautiful UIs, USD pricing, zero understanding of gold shops, no offline-first, no Urdu support.

For an honest comparison guide we recommend our [complete POS guide](/blogs/best-jewellery-pos-software-pakistan-2026).

## Pricing — what gold shop management software should cost

Fair pricing for a single-shop gold-management system in Pakistan: **Rs 500-1,500 / month** plus a one-time training/onboarding fee. Anything 5× higher is enterprise-tier; anything significantly cheaper is a billing app dressed up as management software.

Assan Jewel sticks within that fair band — see [pricing](/#pricing).

## Frequently asked questions

**Q. We have a chain of three shops. Does Assan Jewel handle that?**
Yes — each shop is a tenant in the cloud, and a head-office view rolls up sales and stock across all shops.

**Q. We track gold by tola, not grams. Does it support both?**
Yes — units are configurable and receipts can print in either tola or grams (or both).

**Q. Can we add custom item categories?**
Yes — categories are user-defined. Wedding sets, polki, kundan, silver thaal, gold coins — whatever you sell.

**Q. Will it run on my old Windows 10 PC?**
Yes — Assan Jewel is light. Anything with 8 GB RAM and Windows 10/11 runs it comfortably.

## The verdict

In 2026, the **best gold shop management software in Pakistan** is the one your cashier doesn't curse and your owner can read from the phone. By that bar, **Assan Jewel** is the system we recommend. It is offline-first, purity-aware, complete (sales + inventory + old gold + karigar + reports), well-priced and backed by a Pakistani team in Islamabad.

[Download Assan Jewel free for 30 days →](/#download) and run it through a real week in your shop. The verdict will be obvious by day three.
`,
  },

  // ===========================================================================
  // 4. Complete Guide to Jewellery Shop Automation in Pakistan (2026)
  // ===========================================================================
  {
    slug: "jewellery-shop-automation-pakistan-2026",
    title: "Complete Guide to Jewellery Shop Automation in Pakistan (2026)",
    excerpt:
      "Manual ledgers to live dashboards: a complete 2026 guide to automating a jewellery shop in Pakistan — what to automate first, what to leave alone, and how Assan Jewel makes it possible in a weekend.",
    coverImageAlt:
      "Manual ledger transforming via a gold arrow into a modern jewellery management dashboard on a laptop screen",
    seoTitle:
      "Jewellery Shop Automation in Pakistan (2026) — Complete Guide",
    seoDescription:
      "Step-by-step guide to automating a jewellery shop in Pakistan in 2026: from manual ledger to live dashboard, what to automate first, and how Assan Jewel makes it a weekend project.",
    focusKeyword: "jewellery shop automation Pakistan",
    tags: "automation, digital transformation, jewellery, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Five years ago, a Pakistani jeweller asking about **jewellery shop automation** was rare. In 2026, it is the most common question we get — usually after a load-shedding day cost the owner half a wedding sale, or after a karigar dispute that took three hours and a recount to resolve. This guide walks through what jewellery shop automation actually means in 2026, what to automate first, what to leave alone, and how Assan Jewel can take a shop from "handwritten ledger" to "live dashboard" inside a single weekend.

## What is jewellery shop automation?

Jewellery shop automation is the replacement of repetitive, error-prone manual work with software that does the same job faster, more accurately and with a permanent audit trail. It is **not** robots, AI on every screen, or replacing your sales staff. A well-automated jewellery shop still feels human at the counter — the customer is just served faster and the owner finally has time to think strategically instead of doing arithmetic.

The five categories of work that benefit most from automation in a Pakistani jewellery shop:

1. **Billing math** — gold weight × purity rate + making + wastage − discount = total. Done a hundred times a day, by tired humans, with five-figure amounts on the line.
2. **Inventory tracking** — what came in, what went out, what's still in the safe, and how much it is worth today.
3. **Old-gold and exchange calculations** — gross / stone / net / deduction / payout. Easy to miscalculate by hand.
4. **Karigar weight reconciliation** — gold issued out vs. piece returned vs. expected wastage. The single biggest source of "where did 4 grams go?" arguments.
5. **Reporting** — what did we sell today / this week / this month, and what's our gross margin?

Automate those five, and you have automated 80% of a jewellery shop. Everything else — customer relationship, dispute handling, supplier negotiation, taste — stays beautifully human.

## Why now? Three trends colliding in 2026

Three things have changed at the same time:

- **Gold prices are volatile.** When 22K moves Rs 10,000 per tola in a week, a mis-priced sale isn't a Rs 200 problem — it can be a Rs 20,000 problem.
- **Customers expect digital receipts.** WhatsApp-shared invoices with a logo and a QR code feel professional; a handwritten chit feels small-time.
- **The cost of POS software has collapsed.** What used to cost Rs 80,000 + annual maintenance from a local IT company is now Rs 500-1,000 / month with a 30-day free trial. The economics inverted.

If you have been waiting "until things settle down," 2026 is the year. Things are not going to settle down — your software needs to.

## The 80/20 of jewellery automation: what to automate first

A weekend's work, in this order:

### Saturday morning — install + gold rates
1. Install Assan Jewel on the shop PC (single-click installer). Configure shop name, address, logo.
2. Set today's 24K / 22K / 21K / 18K / silver rates. (This becomes a daily 30-second habit.)
3. Configure receipt header, footer, tax line and terms.

### Saturday afternoon — inventory
4. Walk the counter and the safe. Enter each piece: design code, purity, gross / stone / net weight, image. For shops with 500+ pieces, do it in batches over the next week — there's no need to wait for "complete" before you start billing.
5. Confirm the live "stock value at today's rate" number at the bottom. This is the first time most owners actually know their total stock value to the rupee.

### Saturday evening — customers (top 50)
6. Add your top 50 customers by name, phone and any outstanding khata. The rest will get added automatically as they walk in next week.

### Sunday morning — karigars + suppliers
7. Add each karigar with their per-gram or per-piece wage rule.
8. Add suppliers — the firms you buy bullion / castings / stones from.

### Sunday afternoon — go live
9. Start billing on the new system. Run the old ledger in parallel for one week as a safety net.
10. Install the mobile app on the owner's phone and confirm the dashboard mirrors today's sales.

That's it. By Monday morning, you are billing on the system. By the following Sunday, you delete the parallel ledger.

## What NOT to automate

A few things are better left manual:

- **Customer relationships.** A handwritten "thank you" note in a wedding-set delivery beats an automated email every time.
- **Tasting/judging a stone.** Software won't tell you a sapphire is fake — your eye and a loupe will.
- **Final negotiation.** Discount, payment terms, mehngai — those still happen between two humans across a counter.
- **Tea.** Do not automate tea.

Automation is for the math, not for the relationship.

## A simple before / after

| | Before automation | After automation (Assan Jewel) |
| --- | --- | --- |
| Today's sales total | Counted at 9pm by hand | Live, on the owner's phone at any time |
| Stock value at current rate | "About Rs 2.5 crore… I think" | Exact, refreshed every time rates change |
| Karigar's pending pieces | Memory + notebook | A list, with deadlines, on screen |
| Customer asks "what did I buy last Eid?" | "Let me check the ledger…" (10 minutes) | One search (2 seconds) |
| Monthly tax filing | One long evening with the accountant | One-click report exported as PDF |
| Branded receipt with logo | Ordered specially from the printer | Every receipt, every time, automatically |

The shop owner gets back **5-8 hours every week**. Multiply by 50 weeks. That's the real ROI.

## Common mistakes when automating a jewellery shop

1. **Trying to digitise five years of history before going live.** Don't. Go live with today's data. Backfill history later if at all.
2. **Buying a system that requires internet for every keystroke.** In Pakistan, that's a permanent risk. Insist on offline-first.
3. **Picking a generic retail POS.** "We can customise the gold module for you" usually means "we'll add a free-text field and call it done."
4. **Skipping the karigar module.** This is the single biggest source of weight leakage in a gold shop and the module owners thank us most for after six months.
5. **Not training a backup cashier.** The system is reliable; the human bus factor isn't. Train two people.

## Where Assan Jewel fits

Assan Jewel was designed for exactly this transition. It is:

- **Offline-first** — your shop works through power and internet outages. Read our dedicated [offline jewellery billing guide](/blogs/offline-jewellery-billing-software-pakistan).
- **Purity-aware** — the New Sale screen picks the right rate based on item purity. No mental math.
- **Complete** — sales, inventory, old gold, exchange, repair, custom order, karigar, customer khata, reports, mobile companion. Nothing bolted on; everything native.
- **Affordable** — see [pricing](/#pricing). Starts free for 30 days.
- **Pakistani-built** — by [GOFTECH](/#goftech) in Islamabad, with a team you can call.

It is the system we built specifically because the existing options in Pakistan in 2026 didn't fit how a real gold shop actually works. Read more on our [best gold-shop management software review](/blogs/best-gold-shop-management-software-pakistan-2026).

## Frequently asked questions

**Q. How long does the full transition take?**
A focused weekend gets you live. Full inventory digitisation often takes another 2-3 weeks of part-time work. Karigar and supplier setup happens in the first month organically.

**Q. Do my staff need training?**
The cashier learns the New Sale screen in under an hour. The owner's mobile app needs five minutes. Karigar setup is a 30-minute walkthrough. We do all of this in the onboarding session.

**Q. What if I want to leave Assan Jewel later?**
Your data is yours. You can export a full DB dump and a CSV of every table at any time, from the desktop app.

**Q. Will it work on my old PC?**
Yes — Windows 10/11 with 8 GB RAM is plenty.

**Q. Can multiple staff use it at the same time?**
Yes — Pro plan supports multiple cashier terminals on the same shop LAN, with the desktop as the source of truth.

## The bottom line

**Jewellery shop automation in Pakistan** in 2026 is no longer "should we?" — it is "this weekend or next?" The math favours doing it now: software is cheaper than the leakage of going without it, and the 5-8 hours a week the owner gets back compounds over a year into real strategic capacity.

[Try Assan Jewel free for 30 days →](/#download) and have your shop running on it by Monday morning.
`,
  },

  // ===========================================================================
  // 5. Best Karigar & Workshop Management Software for Jewellery Businesses
  // ===========================================================================
  {
    slug: "karigar-workshop-management-software-jewellery",
    title: "Best Karigar & Workshop Management Software for Jewellery Businesses",
    excerpt:
      "Karigar weight disputes silently eat 2-5% of a jewellery shop's gross every year. This guide shows how proper karigar management software (like Assan Jewel) plugs the leak — with examples, screens and ROI.",
    coverImageAlt:
      "Pakistani karigar at a workbench with hammer and gold ring, beside a digital karigar task list showing assigned weights and deadlines",
    seoTitle:
      "Best Karigar Management Software — Workshop Tracking for Jewellery Shops",
    seoDescription:
      "Karigar weight disputes cost 2-5% of gross every year. See how karigar management software like Assan Jewel tracks issued gold, returned pieces, wastage and wages.",
    focusKeyword: "karigar management software",
    tags: "karigar, workshop, goldsmith, jewellery management",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Ask any Pakistani jeweller what hurts most after a tough month, and a surprising number will not say the gold rate — they will say "karigar". Karigar weight reconciliation, paid-but-not-returned pieces, wastage that crept from 2% to 5% without anyone noticing, wages calculated three different ways depending on who was at the counter that day — these are silent, painful, and almost always avoidable with the right **karigar management software**. This guide explains what karigar management actually is, why it leaks money, and how Assan Jewel's karigar module plugs the hole.

## What is karigar management?

A karigar is a goldsmith — the craftsperson who turns raw gold into finished jewellery. In a typical Pakistani jewellery business, the karigar works in an attached workshop or off-site, and the shop owner issues raw gold (often 22K bars or scrap from old-gold buy-back) to the karigar with a design brief. Days or weeks later, the karigar returns the finished piece. The shop pays the karigar a wage — usually per gram of finished weight, sometimes per piece, sometimes per design complexity.

Karigar management means tracking:

1. **What gold was issued, when, in which purity, at what weight, to which karigar, for which design.**
2. **What piece came back, when, at what finished weight.**
3. **How much gold was "lost" to the casting and polishing process — the wastage.**
4. **Whether the wastage matches the agreed wastage rule.**
5. **How much wage is owed and when it was paid.**
6. **Any outstanding pieces that have not yet returned.**

Without software, all of this lives in a notebook, in the owner's memory, or in the karigar's memory. All three are unreliable on the timescale of a year.

## Why karigar management leaks money (without software)

Five common leaks we see, in roughly increasing order of cost:

### 1. Wastage drift
Agreed wastage is, say, 3%. Over a year, with no tight tracking, real wastage drifts to 4% or 5%. The owner can feel it (gold stock seems lower than the ledger suggests) but cannot prove it. At a karigar handling 2 kg of gold a month, a 1.5% drift is **360 g a year** — at 2026 rates, that's tens of lakhs of rupees, gone, every year.

### 2. Untracked re-issuance
A karigar returns a piece 0.4 g lighter than expected. "Don't worry, I'll make it up next time." Next time never explicitly happens. Repeat 50 times a year per karigar.

### 3. Wage calculation errors
"Per gram of finished weight" is simple in theory. In practice, with multiple karigars, multiple wage rules, advances, holidays and family loans, monthly wage settlements become a contested estimate. Karigars feel underpaid. Owners feel they overpaid. Both can be right depending on the month.

### 4. Lost-piece disputes
A wedding-set casting has been at the workshop for three weeks. Was it issued? When? In whose name? At what weight? Three weeks later, the conversation rarely ends with everyone smiling.

### 5. Karigar attribution
A piece sold last month had a defect. Which karigar made it? Without per-piece tracking, the answer is a guess — and the same karigar will continue producing defects without correction.

## What a real karigar management module needs

The minimum a serious **karigar management software** should track:

| Field | Why it matters |
| --- | --- |
| Karigar profile (name, phone, address, CNIC) | Identity, contactable, formal |
| Per-gram or per-piece wage rules | Multiple wage models, default per karigar |
| Issue slip | Date, purity, weight, design, expected return |
| Return slip | Date, finished weight, photo, wastage calculated |
| Wastage rule | Agreed % per karigar; auto-flag if real exceeds rule |
| Wage ledger | Wages earned, advances paid, balance owed |
| Outstanding pieces | All issued-but-not-returned, with age in days |
| Karigar-of-record on each finished piece | Traceable through every sale |
| Branded slip print | Both issue and return slips with shop logo |

If any of those fields are missing from a system you're evaluating, it isn't really a karigar module — it's a "vendor" tab with karigar in the title.

## How Assan Jewel's karigar module works

Three screens, deliberately designed around the way Pakistani workshops actually function.

### 1. Issue
The owner opens "Karigar → Issue", picks the karigar from a dropdown, picks the purity (24K / 22K / 21K), enters the gross weight being handed over, picks the design (or types it free-form), sets the expected return date, and prints a two-copy issue slip with the shop's logo. One copy goes with the karigar, one stays with the shop. The piece is now in the karigar's "outstanding" pool.

### 2. Receive
When the piece comes back, the owner opens "Karigar → Receive", picks the issue slip (the system shows the original weight), enters the finished gross weight, optionally enters a stone weight, and clicks Save. The system computes:

- **Net finished weight** (gross − stones)
- **Wastage** ((issued − returned) / issued × 100)
- **Wastage status** (within agreed rule? above? below?)
- **Wage** (per the karigar's wage rule)

If wastage exceeds the agreed rule by more than 1%, the row is flagged red — the owner can take it up with the karigar before it becomes a habit.

### 3. Wages
The Wages screen shows, per karigar:

- Wages earned this month
- Advances paid this month
- Total owed
- A printable settlement slip

At month-end, the owner clicks Pay, picks a method, and the system records the payment. The karigar leaves with a signed receipt.

## A worked example

Karigar Hassan, agreed wastage 3%, wage Rs 1,200 per gram of finished work.

- Owner issues 50.0 g of 22K to Hassan for a wedding necklace casting.
- Two weeks later, Hassan returns the piece. Gross weight 47.8 g. No stones.
- System computes: wastage = (50 − 47.8) / 50 = 4.4%. Above the agreed 3% — flagged red.
- System computes: wage owed = 47.8 × Rs 1,200 = Rs 57,360.
- Owner has a one-screen conversation with Hassan about the 1.4% overage. Hassan agrees to absorb 0.5 g worth at next month's settlement. The system records the adjustment.
- Next month's wage settlement: Rs 57,360 (this piece) − 0.5g × Rs 22,000 (the gold rate that day) = Rs 46,360.

In a manual world, that conversation happens once a year, in a heated moment, with no data. In Assan Jewel, it happens once a piece, calmly, with numbers everyone can see.

## ROI: what does this actually save?

A medium Pakistani jewellery shop with two karigars handling 2 kg of gold per month between them:

- Wastage drift recovered: ~1% of issued gold = ~240 g/year ≈ several lakhs in 2026 rates.
- Wage disputes resolved cleanly: priceless (and silent in any spreadsheet).
- Karigar attribution on sold pieces: defect rates drop within 6 months as accountability becomes visible.

Even at conservative numbers, the karigar module alone justifies the system many times over within the first year.

## Frequently asked questions

**Q. Can I track multiple karigars in different workshops?**
Yes — each karigar is a separate profile with their own wastage rule and wage rule. There is no limit.

**Q. What if a karigar runs my own attached workshop and isn't a contractor?**
Same flow — treat the workshop as an internal karigar. The issued / returned / wastage tracking is just as valuable.

**Q. Can I attach a photo to a piece issued or returned?**
Yes — both the issue and receive screens accept a photo. The photo is stored with the slip.

**Q. Does the karigar receive an SMS / WhatsApp when a piece is issued or returned?**
WhatsApp share of the slip is available from the print preview. SMS is on the roadmap.

**Q. What about silver work?**
Fully supported — wastage and wage rules can be set independently per metal.

**Q. Can a karigar log in to see their own ledger?**
Karigar-facing login is on the roadmap. Today, the owner can WhatsApp the karigar a PDF of their ledger any time.

## How karigar management fits the rest of the system

A great karigar module is only valuable if it connects to the rest of the shop:

- **Inventory** — when a karigar returns a piece, it enters inventory at the right weight and purity automatically.
- **Sales** — when that piece is later sold, the karigar-of-record stays attached so attribution remains traceable.
- **Reports** — monthly karigar ledger, year-on-year wastage trend, wage spend by karigar.
- **Mobile** — owner sees outstanding karigar pieces from their phone, anywhere.

In Assan Jewel, all of these are native — read the broader [gold shop management software review](/blogs/best-gold-shop-management-software-pakistan-2026) for how the modules fit together.

## The bottom line

A jewellery shop without karigar tracking is a bucket with a slow leak. You don't notice it day-to-day, but at the end of the year you wonder where the profit went. Proper **karigar management software** — like the module shipped with Assan Jewel — closes the leak, calms the disputes, and makes the workshop side of the business as visible as the counter.

[Try Assan Jewel free for 30 days →](/#download) and run one week of real karigar issue/receive cycles through it. The number at the bottom of the wastage column will tell you everything you need to know.
`,
  },

  // ===========================================================================
  // 6. Managing daily gold rates in a jewellery shop
  // ===========================================================================
  {
    slug: "gold-rate-management-jewellery-shop-pakistan",
    title: "How to Manage Daily Gold Rates in a Jewellery Shop (Pakistan, 2026)",
    excerpt:
      "Daily gold rates change everything in a jewellery shop — pricing, old-gold buying and profit. Here is how Pakistani jewellers manage 24K/22K/21K rates cleanly in 2026.",
    coverImageAlt:
      "Gold rate board showing 24K 22K 21K prices beside a jewellery POS screen on a dark background",
    seoTitle: "Gold Rate Management for Jewellery Shops in Pakistan (2026)",
    seoDescription:
      "A practical 2026 guide to managing daily 24K/22K/21K gold rates in your jewellery shop — pricing, old-gold buying, profit protection, and the software that automates it.",
    focusKeyword: "gold rate management jewellery shop Pakistan",
    tags: "gold rates, jewellery POS, gold shop software, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `In a Pakistani jewellery shop, the **daily gold rate** is the single number that drives everything — the price of every showcase item, what you pay for old gold across the counter, and ultimately your margin on each sale. Get the rate workflow wrong and you either lose money quietly or overcharge customers and lose trust. This guide covers how disciplined jewellers manage gold rates in 2026, and how the right **jewellery POS software** removes the daily guesswork.

## Why daily gold-rate discipline matters

Gold in Pakistan is quoted per tola and per gram, and it moves with the international spot price, the rupee–dollar rate, and local demand. A shop that updates rates once a week is exposed: if the market jumps 3% overnight, every old-gold purchase made on yesterday's rate is an instant loss. The fundamentals every jeweller should lock in:

- **Track each purity separately.** 24K, 22K, 21K, 18K and silver each need their own rate. A ring billed at the 24K rate when it is actually 22K either overcharges the customer or eats your making charge.
- **Separate your buy rate from your sell rate.** The rate you *pay* for old gold should sit a defined margin below the rate you *sell* at. Most shops keep a 2–4% spread.
- **Stamp every transaction with the rate used.** When a dispute or audit comes, you must be able to show the exact rate applied to that exact sale.

## The manual way (and why it breaks)

The traditional approach is a whiteboard rate behind the counter and mental math at the counter. It works until the shop gets busy. During a wedding-season rush, a salesperson under pressure rounds the rate, forgets the wastage, or applies the 24K rate to a 21K item. Multiply a small error by fifty sales a day and the leak is real money. Manual rate boards also leave no record — there is no way to prove later what rate a sale used.

## The software way: rates entered once, applied everywhere

A jewellery-aware POS turns the rate into a single source of truth. In **Assan Jewel**, the owner enters the day's rates each morning:

| Field | Example | Used by |
| --- | --- | --- |
| 24K rate | Rs 275,000 / tola | High-purity bullion & coins |
| 22K rate | Rs 252,000 / tola | Most gold jewellery |
| 21K rate | Rs 240,000 / tola | Imported / lighter pieces |
| Silver rate | Rs 3,500 / tola | Silver items |
| Buy rate | (below sell) | Old-gold purchases |

From that point the **New Sale** screen automatically picks the correct rate by the item's purity, the **old-gold buy-back** screen uses the buying rate, and the **dashboard** shows today's spread. Every sale and every purchase is stamped with the exact rate it used, so your reports and any audit reconcile to the rupee.

> Update the rate once in the morning, and the entire shop — counter staff, old-gold desk, and reports — prices off the same number all day.

## A simple daily routine

1. **Morning:** check the local market rate, enter 24K/22K/21K/silver and your buy rate in the POS.
2. **During the day:** staff bill normally — the system applies the right rate per purity, no mental math.
3. **Evening:** review the day's sales and old-gold purchases; the report shows total weight in/out and margin at the rates used.

## Where this fits in your plan

Per-purity rate management is built into **every** Assan Jewel plan, including the entry-level **Basic** desktop plan. If you also want the rate and the day's numbers on your phone, the **Pro** and **Enterprise** plans add the mobile app plus daily cloud backup and sync. See [pricing](/#pricing) or talk to [our team](/#goftech) about setting up your rate workflow.

Tight rate discipline is the cheapest profit protection a jeweller has. Make the rate a system, not a memory.`,
  },

  // ===========================================================================
  // 7. Old-gold buy-back & exchange
  // ===========================================================================
  {
    slug: "old-gold-exchange-buyback-software-pakistan",
    title: "Old-Gold Buy-Back & Exchange Software for Pakistani Jewellers (2026)",
    excerpt:
      "Old-gold buying and exchange against new jewellery is where margins are won or lost. Here is how to handle deductions, weights and receipts correctly — and the software that does it for you.",
    coverImageAlt:
      "Old gold jewellery on a weighing scale next to a new jewellery set and a printed buy-back receipt",
    seoTitle: "Old-Gold Buy-Back & Exchange Software for Jewellers (Pakistan)",
    seoDescription:
      "How Pakistani jewellers handle old-gold buy-back and exchange in 2026 — deduction %, net weight, today's buy rate, and branded receipts — automated with Assan Jewel.",
    focusKeyword: "old gold buy back software Pakistan",
    tags: "old gold, gold exchange, buyback, jewellery POS, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Buying old gold and accepting exchanges against new jewellery is a daily reality for almost every Pakistani jeweller — and it is where margin quietly leaks if the process is loose. A customer brings in an old set, you weigh it, deduct for stones and impurity, value it at today's buy rate, and either pay cash or adjust it against a new purchase. Every one of those steps is a chance for an error that costs you money. This guide shows how to run **old-gold buy-back and exchange** cleanly, and how purpose-built software removes the risk.

## The two transactions people confuse

- **Old-gold purchase (buy-back):** the customer sells you old gold for cash. You weigh it, deduct, value at the buy rate, and pay out.
- **Exchange:** the customer trades old gold *against* a new piece. The old-gold value is calculated the same way, then subtracted from the new item's price; the customer pays only the difference.

Treating these as the same thing — or as a free-text note on a normal sale — is how shops lose track of weight in and out.

## Getting the weight maths right

Old-gold valuation is a weight calculation, and it must be explicit:

| Step | What it means |
| --- | --- |
| **Gross weight** | Total weight of the old item as received. |
| **Stone / deduction weight** | Weight of stones, kundan, threads removed from the gold. |
| **Net weight** | Gross − stone weight. |
| **Deduction %** | Allowance for impurity / refining loss (e.g. 8–12%). |
| **Final weight** | Net × (1 − deduction %). |
| **Payable** | Final weight × today's buy rate. |

If any of these is done in someone's head, it will eventually be done wrong. Worse, with no record you cannot prove to the customer how you reached the figure — which damages trust on the spot.

## Why software wins here

In **Assan Jewel**, old-gold buy-back and exchange are first-class modules, not notes bolted onto a sale. The server **recomputes** net weight, final weight and the payable amount from the inputs — it never trusts a typed-in total — so the figure is always internally consistent. The transaction is stamped with today's buy rate, and the customer walks away with a **branded receipt** showing exactly how the value was reached: gross, stones, net, deduction %, rate, and payable.

> When the customer can see gross weight, deduction and rate printed on a receipt with your shop's logo, the negotiation ends and trust begins.

On an exchange, the old-gold value drops straight onto the new sale and the balance is calculated for you — no separate slip, no mental subtraction. Because every purchase and exchange is recorded, your reports show total old-gold weight bought this month, what you paid, and how it nets against new sales.

## Common mistakes to avoid

- **No deduction policy.** Decide your standard deduction % and let the system apply it consistently instead of negotiating it fresh each time.
- **Yesterday's rate.** Old-gold must use *today's* buy rate. A POS that pulls the current rate automatically prevents this.
- **Unrecorded exchanges.** If exchanges live as notes, your stock and gold-weight ledger drift out of reality within weeks.

## Where this fits

Old-gold buy-back and exchange ship in **every** Assan Jewel plan, including **Basic**. The **Pro** and **Enterprise** plans add the mobile app and cloud sync so the owner can review old-gold buying from anywhere. See [pricing](/#pricing) or [contact us](/#goftech) to set up your deduction policy.

Old gold should be one of your most profitable counters. Make the maths a system and that profit stops leaking.`,
  },

  // ===========================================================================
  // 8. Inventory management with barcodes & tags
  // ===========================================================================
  {
    slug: "jewellery-inventory-management-barcode-tags-pakistan",
    title: "Jewellery Inventory Management with Barcodes & Tags (Pakistan, 2026)",
    excerpt:
      "Hundreds of pieces, each with its own weight and purity — jewellery inventory is hard. Here is how barcode and tag-based stock control keeps a Pakistani gold shop accurate in 2026.",
    coverImageAlt:
      "Jewellery pieces with printed barcode tags being scanned into an inventory POS screen",
    seoTitle: "Jewellery Inventory Management with Barcodes (Pakistan 2026)",
    seoDescription:
      "A 2026 guide to barcode and tag-based jewellery inventory management for Pakistani gold shops — stock accuracy, valuation at live rates, and shrinkage control.",
    focusKeyword: "jewellery inventory management software Pakistan",
    tags: "inventory management, barcode, jewellery POS, gold shop, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `A jewellery shop's stock is its bank balance sitting in a showcase — and it is far harder to track than ordinary retail. Every piece has its own weight, purity, making charge and stones; two rings that look identical can be worth different amounts. Counting by eye does not work past a few dozen pieces. This is why serious Pakistani jewellers move to **barcode and tag-based inventory management**. Here is how it works and why it matters in 2026.

## Why jewellery inventory is uniquely hard

- **Every item is unique.** Weight and purity differ piece to piece, so you cannot track by "quantity" alone.
- **Value floats with the gold rate.** The same stock is worth more or less each day as rates move.
- **High value, small size.** A piece that fits in a pocket can be worth lakhs — shrinkage is expensive and easy to miss.
- **Frequent movement.** Pieces go to karigars, come back, move between branches, and get melted into old gold.

## The barcode + tag approach

Each piece gets a printed **tag** carrying a unique code (and often a barcode) tied to its record in the POS — weight, purity, category, making charge and cost. From then on:

| Action | With tags/barcodes |
| --- | --- |
| **Billing** | Scan the tag at the counter; the item, weight and purity load instantly — no manual entry, no wrong-purity errors. |
| **Stock-take** | Scan the showcase; the system flags anything missing or unexpected in minutes, not hours. |
| **Valuation** | The POS values all in-stock pieces at today's rate for an instant, accurate stock-worth figure. |
| **Audit trail** | Every item carries a log: added, sold, returned, sent to karigar, deleted. |

## What good inventory software gives you

In **Assan Jewel**, inventory is built for jewellery from the ground up:

- **Per-item records** with category, metal type, purity, gross/stone/net weight, making charge, stones price and cost — each with a unique tag and barcode.
- **Tag & barcode printing** so you can label new stock the moment it arrives.
- **Inventory logs** that record every change to a piece, giving you a clean audit trail and making shrinkage obvious.
- **Live stock valuation** at the current gold rate, so you always know the rupee value sitting in your showcases.
- **Tamper-resistant stock maths** — when a piece is sold, stock is decremented atomically by the sale, so the system can never oversell or drift negative even during a busy rush.

> The day you can scan your entire showcase and reconcile it in fifteen minutes is the day inventory stops being a worry and starts being a number you trust.

## Practical tips for rolling it out

1. **Tag everything once.** Set aside a quiet day to label existing stock; from then on, tag new pieces as they arrive.
2. **Stock-take on a schedule.** Weekly for high-value showcases, monthly for the full shop. Short and frequent beats a yearly marathon.
3. **Investigate every mismatch.** A missing tag is either a sale that was not billed, a piece with a karigar, or shrinkage — find out which.

## Where this fits

Barcode and tag-based inventory is included in **every** Assan Jewel plan, starting with **Basic**. Step up to **Pro** or **Enterprise** to also see stock value and movement on the mobile app with cloud sync. Explore [pricing](/#pricing) or [reach our team](/#goftech).

Your stock is your capital. Tag it, scan it, value it daily — and it stops being a mystery.`,
  },

  // ===========================================================================
  // 9. Digital khata & accounting
  // ===========================================================================
  {
    slug: "jewellery-shop-khata-accounting-software-pakistan",
    title: "Digital Khata & Accounting Software for Jewellery Shops in Pakistan",
    excerpt:
      "Udhaar registers and paper khatas cost jewellers money in forgotten dues and lost records. Here is how digital khata and accounting works for a Pakistani gold shop in 2026.",
    coverImageAlt:
      "A paper udhaar khata register next to a digital customer ledger on a jewellery POS screen",
    seoTitle: "Digital Khata & Accounting for Jewellery Shops (Pakistan)",
    seoDescription:
      "Replace the paper udhaar khata with digital customer ledgers and accounting built for Pakistani jewellers — dues tracking, payments, expenses and clean reports.",
    focusKeyword: "jewellery shop accounting software Pakistan",
    tags: "khata, udhaar, accounting, jewellery POS, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `Walk into most Pakistani jewellery shops and you will still find a paper **khata** — the udhaar register where customer dues, advances and part-payments are written by hand. It works until a page tears, a number is misread, or the person who "remembers everything" is on leave. In 2026, the shops that protect their cash flow have moved their khata and day-to-day accounting into software. Here is what that looks like and why it pays for itself quickly.

## The hidden cost of the paper khata

- **Forgotten dues.** A receivable that is not chased is a receivable that is not collected. Paper registers make it easy to lose track of who owes what.
- **Disputes.** "I already paid Rs 50,000" is hard to argue against a smudged register. A clean ledger ends the conversation.
- **No real-time picture.** With paper, the owner cannot answer "how much is outstanding in the market right now?" without an hour of adding up.
- **Single point of failure.** Fire, water, theft or a lost register can erase years of records.

## What digital khata actually changes

A digital customer ledger ties every sale, advance and payment to a customer record. The dues update themselves:

| Event | What the ledger does |
| --- | --- |
| Credit sale | Adds the unpaid balance to the customer's dues automatically. |
| Part-payment | Records the payment and reduces the balance — with a date and amount. |
| Advance on a custom order | Tracked against the order, then settled on delivery. |
| Refund / return | Reverses the right amount so the balance stays honest. |

Because the balance is **derived** from real transactions rather than typed in by hand, it cannot be quietly edited or fall out of step with reality.

## Accounting that fits a gold shop

Beyond customer dues, a jeweller needs day-to-day books: shop expenses, karigar wages, daily sales and a clean monthly picture. In **Assan Jewel** these are built in:

- **Customer ledgers** with running dues, payment history and advances.
- **Expense tracking** by category (rent, utilities, wages, polish, misc) so you see where money goes.
- **Daily / weekly / monthly reports** — sales, payments received, outstanding dues, and stock value at the current rate.
- **Tax-friendly summaries** that your accountant and the FBR can actually work with.

> The first time an owner pulls up "total outstanding in the market" in two seconds instead of two hours, the paper khata never comes back.

## Trust and safety

Money records demand integrity. Assan Jewel keeps the books honest by design: totals and dues are recomputed by the system rather than trusted from a form, financial records are never silently deleted, and on the **Pro** and **Enterprise** plans every transaction is backed up to your private cloud daily — so a stolen laptop or a dead hard drive never means a destroyed ledger.

## Where this fits

Customer ledgers, expenses and reports are part of **every** Assan Jewel plan, including **Basic** on the desktop. **Pro** and **Enterprise** add the mobile app — check today's dues from your phone — plus daily cloud backup and sync. See [pricing](/#pricing) or [talk to us](/#goftech).

Your khata is your cash flow. Move it off paper and you stop leaving money in the market.`,
  },

  // ===========================================================================
  // 10. WhatsApp receipts & customer retention
  // ===========================================================================
  {
    slug: "whatsapp-receipts-jewellery-shop-pakistan",
    title: "WhatsApp Receipts for Jewellery Shops: A 2026 Guide for Pakistani Jewellers",
    excerpt:
      "Branded WhatsApp and PDF receipts do more than record a sale — they build trust and bring customers back. Here is how Pakistani jewellers use them in 2026.",
    coverImageAlt:
      "A branded jewellery sale receipt being shared on WhatsApp from a mobile phone",
    seoTitle: "WhatsApp Receipts for Jewellery Shops in Pakistan (2026)",
    seoDescription:
      "How Pakistani jewellers use branded WhatsApp and PDF receipts in 2026 to build trust, reduce disputes and bring customers back — with Assan Jewel jewellery POS.",
    focusKeyword: "WhatsApp receipts jewellery shop Pakistan",
    tags: "WhatsApp receipts, customer retention, jewellery POS, Pakistan",
    authorName: "GOFTECH Editorial",
    status: "published",
    content: `In Pakistan, WhatsApp is where business actually happens — and jewellery is no exception. A handwritten slip gets lost in a handbag; a **branded WhatsApp receipt** sits in the customer's chat forever, carrying your shop's name every time they scroll past it. In 2026, smart jewellers treat the receipt not as paperwork but as a retention tool. Here is how to use it well.

## Why the receipt is a marketing asset

A jewellery receipt is one of the few things every single customer takes home. If it is a plain slip, it does nothing. If it is a clean, branded document with your logo, contact details and a clear breakdown, it works for you long after the sale:

- **It builds trust.** A professional receipt showing weight, purity, making charge and rate signals a serious shop.
- **It reduces disputes.** When the breakdown is in writing, "you overcharged me" conversations end before they start.
- **It keeps you one tap away.** Your name, number and address live in the customer's WhatsApp — the next time they need a gift, you are right there.

## What belongs on a jewellery receipt

| Element | Why |
| --- | --- |
| Shop logo & name | Brand recall every time the receipt is seen. |
| Item, weight, purity | Proof of exactly what was sold. |
| Making charge, stones, wastage | Transparent breakdown builds trust. |
| Gold rate applied | Removes any pricing doubt. |
| Tax line | Compliance and professionalism. |
| Contact details & terms | Easy reorder; clear exchange/return policy. |

## Print, PDF, and WhatsApp — all from one sale

In **Assan Jewel**, every sale produces a receipt in three forms from a single click:

- **Printed** for the customer at the counter.
- **PDF** for your records and for emailing.
- **WhatsApp-ready** so you can send the branded receipt straight to the customer's phone.

The same applies to old-gold purchases, exchanges and repairs — each prints its own branded receipt, so customers get a professional document for every interaction, not just new-jewellery sales. The receipt carries *your* logo, *your* shop name, *your* contact details and *your* terms — fully customisable from the settings screen.

> The cheapest loyalty programme a jeweller has is a receipt the customer is proud to keep — and that sits in their WhatsApp with your number on it.

## Turning receipts into repeat business

1. **Always send the WhatsApp receipt**, even when the customer also takes a printed one. It plants your number in their chat.
2. **Keep your branding consistent** — same logo, same shop name, same tone — so customers recognise you instantly.
3. **Use the saved contact** for festival and wedding-season greetings; a customer who already has your branded receipt is an easy customer to bring back.

## Where this fits

Branded PDF and WhatsApp receipts are included in **every** Assan Jewel plan, including **Basic** on the desktop. The **Pro** and **Enterprise** plans add the mobile app — issue and share receipts from anywhere — plus daily cloud backup and sync. Browse [pricing](/#pricing) or [contact our team](/#goftech) to set up your branded receipt.

A receipt is the last thing you hand a customer and the first thing that brings them back. Make it count.`,
  },
];

async function run() {
  console.log(`\n🌱  Seeding ${POSTS.length} blog posts…\n`);
  let inserted = 0;
  let updated = 0;
  for (const p of POSTS) {
    const cover = `/blog-assets/heroes/${p.slug}.svg`;
    const reading = readingMinutes(p.content);
    // ON DUPLICATE KEY UPDATE keyed on slug (unique) → safe to re-run.
    const [r] = await pool.query(
      `INSERT INTO blogs
        (slug, title, excerpt, content, coverImage, coverImageAlt,
         seoTitle, seoDescription, focusKeyword, tags, authorName,
         status, readingMinutes, publishedAt)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NOW())
       ON DUPLICATE KEY UPDATE
         title=VALUES(title), excerpt=VALUES(excerpt), content=VALUES(content),
         coverImage=VALUES(coverImage), coverImageAlt=VALUES(coverImageAlt),
         seoTitle=VALUES(seoTitle), seoDescription=VALUES(seoDescription),
         focusKeyword=VALUES(focusKeyword), tags=VALUES(tags),
         authorName=VALUES(authorName), status=VALUES(status),
         readingMinutes=VALUES(readingMinutes),
         publishedAt=COALESCE(publishedAt, NOW())`,
      [
        p.slug,
        p.title,
        p.excerpt,
        p.content,
        cover,
        p.coverImageAlt,
        p.seoTitle,
        p.seoDescription,
        p.focusKeyword,
        p.tags,
        p.authorName,
        p.status,
        reading,
      ]
    );
    // mysql2 affectedRows is 1 for new INSERT, 2 for UPDATE on duplicate key
    if (r.affectedRows === 1) inserted += 1;
    else updated += 1;
    console.log(`  ✓  ${p.slug}  (${reading} min)`);
  }
  console.log(`\n✅  Done. Inserted: ${inserted} · Updated: ${updated}\n`);
}

run()
  .catch((err) => {
    console.error("Seed failed:", err);
    process.exit(1);
  })
  .finally(() => pool.end());
