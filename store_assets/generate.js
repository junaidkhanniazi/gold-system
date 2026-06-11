/* Store-asset generator for "Jewellery Manager" (Assan Jewel).
 * Emits self-contained HTML files (one per screenshot) that headless Chrome
 * renders at exact store pixel sizes. Uses the app's real DsColors tokens and
 * faithfully recreates the actual mobile screens. No external assets except
 * the inlined logo. */
const fs = require('fs');
const path = require('path');

const HTML = path.join(__dirname, 'html');
const LOGO = 'data:image/png;base64,' + fs.readFileSync(path.join(HTML, 'logo.b64'), 'utf8').trim();

// ── Brand tokens (mirror lib/design_system/tokens/ds_colors.dart) ──────────
const C = {
  gold50:'#FAF5EB', gold100:'#F1E6CC', gold200:'#E6D4A8', gold300:'#DCC28A',
  gold400:'#D0AE70', gold500:'#C6A15A', gold600:'#A8853F', gold700:'#8A6B2D',
  gold800:'#6C5320', gold900:'#4E3B16',
  ink900:'#0F1115', ink800:'#181A20', ink700:'#2A2D33', ink600:'#3F4248',
  ink500:'#5C6068', ink400:'#80848C', ink300:'#A2A6AC', ink200:'#C8CACF',
  ink100:'#E7E8EA', ink50:'#F3F4F5',
  surface0:'#FFFFFF', surface1:'#FBFAF7', surface2:'#F4F1EA',
  success:'#2F8F5E', successSoft:'#E3F1EA', warning:'#B97C1F', warningSoft:'#FAEDD6',
  danger:'#B23A2F', dangerSoft:'#F5DDD9', info:'#3B6FA8', infoSoft:'#DFEAF5',
};
const SERIF = `'Bodoni 72','Didot','Playfair Display',Georgia,serif`;
const SANS  = `-apple-system,'Helvetica Neue','Avenir Next',Arial,sans-serif`;

// ── Feather-style inline icons ─────────────────────────────────────────────
const IP = {
  menu:'<path d="M3 6h18M3 12h18M3 18h18"/>',
  search:'<circle cx="11" cy="11" r="7"/><path d="M21 21l-4.3-4.3"/>',
  bell:'<path d="M18 8a6 6 0 0 0-12 0c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.7 21a2 2 0 0 1-3.4 0"/>',
  bag:'<path d="M6 2 3 6v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2V6l-3-4z"/><path d="M3 6h18"/><path d="M16 10a4 4 0 0 1-8 0"/>',
  userPlus:'<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M19 8v6M22 11h-6"/>',
  users:'<path d="M17 21v-2a4 4 0 0 0-4-4H5a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>',
  diamond:'<path d="M6 3h12l4 6-10 12L2 9z"/><path d="M2 9h20M12 21 8 9l2-6M12 21l4-12-2-6"/>',
  wallet:'<path d="M21 12V7H5a2 2 0 0 1 0-4h14v4"/><path d="M3 5v14a2 2 0 0 0 2 2h16v-5"/><path d="M18 12a2 2 0 0 0 0 4h4v-4z"/>',
  award:'<circle cx="12" cy="8" r="6"/><path d="M8.2 13.9 7 22l5-3 5 3-1.2-8.1"/>',
  swap:'<path d="M17 1l4 4-4 4"/><path d="M3 11V9a4 4 0 0 1 4-4h14"/><path d="M7 23l-4-4 4-4"/><path d="M21 13v2a4 4 0 0 1-4 4H3"/>',
  wrench:'<path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.77-3.77a6 6 0 0 1-7.94 7.94l-6.91 6.91a2.12 2.12 0 0 1-3-3l6.91-6.91a6 6 0 0 1 7.94-7.94l-3.76 3.76z"/>',
  pen:'<path d="M12 19l7-7 3 3-7 7-3-3z"/><path d="M18 13l-1.5-7.5L2 2l3.5 14.5L13 18l5-5z"/><path d="M2 2l7.6 7.6"/><circle cx="11" cy="11" r="2"/>',
  up:'<path d="M23 6l-9.5 9.5-5-5L1 18"/><path d="M17 6h6v6"/>',
  down:'<path d="M23 18l-9.5-9.5-5 5L1 6"/><path d="M17 18h6v-6"/>',
  receipt:'<path d="M4 2v20l2-1 2 1 2-1 2 1 2-1 2 1 2-1 2 1V2l-2 1-2-1-2 1-2-1-2 1-2-1-2 1z"/><path d="M8 8h8M8 12h8M8 16h5"/>',
  scale:'<path d="M12 3v18M5 7h14"/><path d="M5 7 2 13a3 3 0 0 0 6 0L5 7zM19 7l-3 6a3 3 0 0 0 6 0l-3-6zM8 21h8"/>',
  star:'<path d="M12 2l3 6.5 7 .9-5 4.8 1.3 7L12 18l-6.3 3.2L7 14.2l-5-4.8 7-.9z"/>',
  warn:'<path d="M10.3 3.9 1.8 18a2 2 0 0 0 1.7 3h17a2 2 0 0 0 1.7-3L13.7 3.9a2 2 0 0 0-3.4 0z"/><path d="M12 9v4M12 17h.01"/>',
  plus:'<path d="M12 5v14M5 12h14"/>',
  cal:'<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
  clock:'<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  chart:'<path d="M3 3v18h18"/><path d="M7 14v4M12 9v9M17 5v13"/>',
  chev:'<path d="M9 18l6-6-6-6"/>',
  bank:'<path d="M3 21h18M4 10h16M5 21V10M19 21V10M9 21v-6h6v6M12 3 4 7h16z"/>',
  box:'<path d="M21 8 12 3 3 8v8l9 5 9-5z"/><path d="M3 8l9 5 9-5M12 13v8"/>',
  card:'<rect x="2" y="5" width="20" height="14" rx="2"/><path d="M2 10h20"/>',
  print:'<path d="M6 9V2h12v7M6 18H4a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h16a2 2 0 0 1 2 2v3a2 2 0 0 1-2 2h-2"/><path d="M6 14h12v8H6z"/>',
  check:'<path d="M20 6 9 17l-5-5"/>',
  phone:'<path d="M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3 19.5 19.5 0 0 1-6-6 19.8 19.8 0 0 1-3-8.6A2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1.9.3 1.8.6 2.6a2 2 0 0 1-.5 2.1L8.1 9.9a16 16 0 0 0 6 6l1.5-1.1a2 2 0 0 1 2.1-.5c.8.3 1.7.5 2.6.6a2 2 0 0 1 1.7 2z"/>',
};
const icon = (n, {size=20, color='currentColor', sw=2}={}) =>
  `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="${color}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round" style="display:block">${IP[n]}</svg>`;

// ── Phone-screen primitives (logical 440px wide) ───────────────────────────
const Rs = n => 'Rs ' + n.toLocaleString('en-US');

function statusBar(){
  return `<div class="sbar">
    <div class="time">9:41</div>
    <div class="sb-right">
      <svg width="18" height="12" viewBox="0 0 18 12" fill="#fff"><rect x="0" y="7" width="3" height="5" rx="1"/><rect x="5" y="4.5" width="3" height="7.5" rx="1"/><rect x="10" y="2" width="3" height="10" rx="1"/><rect x="15" y="0" width="3" height="12" rx="1" opacity=".5"/></svg>
      <svg width="17" height="12" viewBox="0 0 17 12" fill="none" stroke="#fff" stroke-width="1.4"><path d="M1 4.2a11 11 0 0 1 15 0M3.5 6.8a7.3 7.3 0 0 1 10 0M6 9.3a3.6 3.6 0 0 1 5 0"/><circle cx="8.5" cy="10.8" r=".9" fill="#fff" stroke="none"/></svg>
      <div class="batt"><span></span></div>
    </div>
  </div>`;
}

function header(title, subtitle, {online=true}={}){
  const chip = online
    ? `<div class="ochip"><span class="dot"></span>Online</div>`
    : '';
  return `<div class="hdr">
    <div class="hicon">${icon('menu',{size:22,color:'#F5F5F6'})}</div>
    <div class="htxt"><div class="htitle">${title}</div><div class="hsub">${subtitle}</div></div>
    ${chip}
    <div class="hicon sm">${icon('bell',{size:18,color:'#B7BAC1'})}</div>
  </div>`;
}

const card = (title, iconName, tone, bodyHtml) => `
  <div class="card">
    <div class="card-h">
      <div class="ci" style="background:${tone}26">${icon(iconName,{size:16,color:tone})}</div>
      <div class="card-t">${title}</div>
    </div>
    <div class="card-div"></div>
    <div class="card-b">${bodyHtml}</div>
  </div>`;

const sectionTitle = t => `<div class="sect">${t}</div>`;

// ── Screen bodies ──────────────────────────────────────────────────────────
function dashboardBody(){
  const qa = [
    ['New sale','bag'],['Customer','userPlus'],['Inventory','diamond'],['Expense','wallet'],
    ['Old gold','award'],['Exchange','swap'],['Repair','wrench'],['Custom','pen'],
  ].map(([t,i])=>`<div class="qa"><div class="qa-ic">${icon(i,{size:20,color:C.gold700})}</div><div class="qa-t">${t}</div></div>`).join('');

  const stat = (label,val,ic,tone)=>`<div class="stat">
      <div class="stat-top"><span>${label}</span><span class="stat-ic" style="background:${tone}24">${icon(ic,{size:14,color:tone})}</span></div>
      <div class="stat-v">${val}</div></div>`;

  const sales = [['Ayesha Khan','248,500'],['Hassan Raza','86,200'],['Fatima Noor','164,000']]
    .map(([n,a])=>`<div class="drow"><div class="dl">${n}</div><div class="dm">2026-06-09</div><div class="dt" style="color:${C.success}">Rs ${a}</div></div>`).join('');

  return `
    <div class="rates">
      <div class="rates-ic">${icon('chart',{size:18,color:C.gold400})}</div>
      <div class="rates-row">
        ${[['24K','24,300'],['22K','22,275'],['21K','21,260'],['Silver','295']]
          .map(([k,v],idx)=>`${idx?'<div class="rsep"></div>':''}<div class="ritem"><div class="rk">${k}</div><div class="rv">Rs ${v}</div></div>`).join('')}
      </div>
    </div>
    ${sectionTitle('Quick actions')}
    <div class="qa-grid">${qa}</div>
    ${sectionTitle("Today's overview")}
    <div class="stat-grid">
      ${stat('Sales amount', Rs(498800), 'receipt', C.success)}
      ${stat('Sales count','14','bag',C.gold600)}
      ${stat('Payments', Rs(312000),'card',C.warning)}
      ${stat('Expenses', Rs(18300),'down',C.danger)}
    </div>
    <div class="stat full">
      <div class="stat-top"><span>Profit today</span><span class="stat-ic" style="background:${C.gold700}24">${icon('up',{size:14,color:C.gold700})}</span></div>
      <div class="stat-v big">${Rs(151700)}</div>
    </div>
    ${sectionTitle('Latest sales')}
    ${card('Recent transactions','clock',C.gold600, sales)}
  `;
}

function billingBody(){
  const item = (name,meta,amt)=>`<div class="li">
      <div class="li-ic">${icon('diamond',{size:16,color:C.gold600})}</div>
      <div class="li-x"><div class="li-n">${name}</div><div class="li-m">${meta}</div></div>
      <div class="li-a">${amt}</div></div>`;
  const trow=(l,v,tone)=>`<div class="trow"><span>${l}</span><span style="${tone?`color:${tone}`:''}">${v}</span></div>`;
  return `
    <div class="cust">
      <div class="ava">A</div>
      <div class="cust-x"><div class="cust-n">Ayesha Khan</div><div class="cust-m">0300-1234567 · Walk-in</div></div>
      <div class="cust-tag">New sale</div>
    </div>
    ${card('Items','bag',C.gold600, `
      ${item('22K Gold Ring','8.250 g · Rs 22,275/g · MC 12%', Rs(206700))}
      ${item('Diamond Pendant','3.100 g · 0.45 ct · 18K', Rs(184500))}
      ${item('Gold Chain','11.40 g · 21K · MC 8%', Rs(261600))}
    `)}
    <div class="card">
      <div class="card-b tot">
        ${trow('Gross amount', Rs(652800))}
        ${trow('Making charges', Rs(41200))}
        ${trow('Old gold adjusted', '− '+Rs(38000), C.danger)}
        ${trow('GST (3%)', Rs(19700))}
        <div class="tot-div"></div>
        <div class="trow grand"><span>Grand total</span><span>${Rs(675700)}</span></div>
        <div class="pay">
          <div class="pchip on">${icon('card',{size:13,color:'#fff'})}<span>Cash</span></div>
          <div class="pchip">${icon('bank',{size:13,color:C.ink500})}<span>Bank</span></div>
          <div class="pgap"></div>
          <div class="pbal"><div class="pbal-l">Balance due</div><div class="pbal-v">${Rs(0)}</div></div>
        </div>
      </div>
    </div>
    <div class="cta">${icon('print',{size:18,color:'#3a2c0d'})}<span>Save &amp; print receipt</span></div>
  `;
}

function inventoryBody(){
  const chips=['All','Rings','Necklace','Bangles','Earrings']
    .map((c,i)=>`<div class="fchip ${i===0?'on':''}">${c}</div>`).join('');
  const it=(n,cat,karat,wt,qty,price,low)=>`<div class="inv">
      <div class="inv-ic">${icon('diamond',{size:18,color:C.gold600})}</div>
      <div class="inv-x">
        <div class="inv-n">${n}</div>
        <div class="inv-meta"><span class="kchip">${karat}</span><span>${wt} g</span><span>·</span><span>${cat}</span></div>
      </div>
      <div class="inv-r">
        <div class="inv-p">${price}</div>
        ${low?`<div class="lowbadge">Low · ${qty}</div>`:`<div class="qbadge">Qty ${qty}</div>`}
      </div></div>`;
  return `
    <div class="searchbar">${icon('search',{size:17,color:C.ink400})}<span>Search items, SKU or category</span></div>
    <div class="fchips">${chips}</div>
    <div class="inv-list">
      ${it('Bridal Necklace Set','Necklace','22K','64.200','3', Rs(1485000))}
      ${it('Classic Gold Bangles','Bangles','21K','28.500','6', Rs(648000))}
      ${it('Solitaire Diamond Ring','Rings','18K','4.100','2', Rs(312000), true)}
      ${it('Pearl Drop Earrings','Earrings','22K','6.800','9', Rs(168000))}
      ${it('Curb Gold Chain','Necklace','21K','15.300','4', Rs(351000))}
      ${it('Engagement Band','Rings','22K','5.600','1', Rs(142000), true)}
    </div>`;
}

function ratesBody(){
  const rc=(k,val,delta,upd)=>`<div class="rate">
      <div class="rate-k">${k}<span class="rate-u">per gram</span></div>
      <div class="rate-v">${val}</div>
      <div class="rate-d" style="color:${upd?C.success:C.danger}">${icon(upd?'up':'down',{size:13,color:upd?C.success:C.danger})}<span>${delta}</span></div>
    </div>`;
  return `
    <div class="rates big-rates">
      <div><div class="rk2">LIVE GOLD RATES</div><div class="rdate">Updated · 09 Jun 2026, 10:24 AM</div></div>
      <div class="rates-ic lg">${icon('chart',{size:22,color:C.gold400})}</div>
    </div>
    <div class="rate-grid">
      ${rc('24K Gold', Rs(24300),'+180', true)}
      ${rc('22K Gold', Rs(22275),'+165', true)}
      ${rc('21K Gold', Rs(21260),'+158', true)}
      ${rc('18K Gold', Rs(18225),'−40', false)}
    </div>
    <div class="rate wide">
      <div class="rate-k">Silver<span class="rate-u">per gram</span></div>
      <div class="rate-v">${Rs(295)}</div>
      <div class="rate-d" style="color:${C.success}">${icon('up',{size:13,color:C.success})}<span>+4</span></div>
    </div>
    <div class="cta">${icon('plus',{size:18,color:'#3a2c0d'})}<span>Update today's rates</span></div>
    <div class="note">${icon('check',{size:14,color:C.success})}<span>These rates auto-apply to every new bill, exchange &amp; old-gold purchase.</span></div>
  `;
}

function customersBody(){
  const sum=(l,v,tone)=>`<div class="csum"><div class="csum-v" style="color:${tone}">${v}</div><div class="csum-l">${l}</div></div>`;
  const cu=(n,ph,bal,clear)=>`<div class="cu">
      <div class="ava sm">${n[0]}</div>
      <div class="cu-x"><div class="cu-n">${n}</div><div class="cu-m">${ph}</div></div>
      ${clear?`<div class="cu-clear">Clear</div>`:`<div class="cu-due">${bal} due</div>`}</div>`;
  return `
    <div class="searchbar">${icon('search',{size:17,color:C.ink400})}<span>Search by name or phone</span></div>
    <div class="csum-row">
      ${sum('Customers','312',C.ink700)}
      ${sum('With balance','47',C.warning)}
      ${sum('Total due',Rs(1240000),C.danger)}
    </div>
    <div class="inv-list">
      ${cu('Ayesha Khan','0300-1234567','', true)}
      ${cu('Bilal Ahmed','0321-9988776', Rs(24500))}
      ${cu('Fatima Noor','0345-5566778','', true)}
      ${cu('Hassan Raza','0301-4455667', Rs(118000))}
      ${cu('Zainab Ali','0333-2211009','', true)}
      ${cu('Usman Tariq','0312-7788990', Rs(9200))}
    </div>`;
}

function reportsBody(){
  const bars=[60,42,78,55,90,70,84];
  const chart=bars.map((h,i)=>`<div class="bar" style="height:${h}%;${i===4?`background:${C.gold500}`:''}"></div>`).join('');
  const big=(l,v,tone,ic)=>`<div class="rstat"><div class="rstat-ic" style="background:${tone}24">${icon(ic,{size:15,color:tone})}</div><div><div class="rstat-l">${l}</div><div class="rstat-v" style="color:${tone}">${v}</div></div></div>`;
  const row=(l,v,ic,tone)=>`<div class="irow"><span class="iro-ic" style="background:${tone}22">${icon(ic,{size:13,color:tone})}</span><span class="iro-l">${l}</span><span class="iro-v">${v}</span></div>`;
  return `
    <div class="period">${icon('cal',{size:15,color:C.gold700})}<span>June 2026</span>${icon('chev',{size:15,color:C.ink400})}</div>
    <div class="rstat-row">
      ${big('Revenue', Rs(4860000), C.success,'up')}
      ${big('Net profit', Rs(1124000), C.gold700,'star')}
    </div>
    ${card('Daily sales — this week','chart',C.gold600, `
      <div class="chart">${chart}</div>
      <div class="chart-x"><span>Mon</span><span>Tue</span><span>Wed</span><span>Thu</span><span>Fri</span><span>Sat</span><span>Sun</span></div>
    `)}
    ${card('Old gold &amp; exchange','award',C.gold700, `
      ${row('Old gold purchased','1,284 g', 'award', C.gold600)}
      <div class="card-div2"></div>
      ${row('Exchange transactions','38', 'swap', C.info)}
      <div class="card-div2"></div>
      ${row('Total expenses', Rs(642000), 'down', C.danger)}
    `)}
  `;
}

// ── Screen definitions ─────────────────────────────────────────────────────
const SCREENS = [
  { title:'Dashboard', subtitle:'Today at a glance', body:dashboardBody,
    eyebrow:'ALL-IN-ONE DASHBOARD', h:['Run your ','jewellery shop',' from one screen'],
    sub:'Live gold rates, sales, stock and profit — the whole shop at a glance.' },
  { title:'New sale', subtitle:'Billing & invoice', body:billingBody,
    eyebrow:'SMART BILLING', h:['Bill gold in ','seconds','—not minutes'],
    sub:'Weight, karat, making charges, stones, old-gold &amp; tax auto-calculated.' },
  { title:'Inventory', subtitle:'Stock & items', body:inventoryBody,
    eyebrow:'INVENTORY CONTROL', h:['Track every ','gram',' of stock'],
    sub:'Organise by karat, category &amp; purity with automatic low-stock alerts.' },
  { title:'Gold rates', subtitle:'Daily rates', body:ratesBody,
    eyebrow:'LIVE RATES', h:['Daily ','gold & silver',' rates'],
    sub:'Set 24K, 22K, 21K &amp; silver rates that flow into every single bill.' },
  { title:'Customers', subtitle:'Ledger & balances', body:customersBody,
    eyebrow:'CUSTOMER LEDGER', h:['Customer ','khata',' & udhaar'],
    sub:'Balances, payment history and due reminders — all in one place.' },
  { title:'Reports', subtitle:'Profit & insights', body:reportsBody,
    eyebrow:'REPORTS & PROFIT', h:['Know your ','profit',', daily'],
    sub:'Sales, expenses, old-gold &amp; exchange reports that always add up.' },
];

// ── Shared CSS for the phone screen (logical 440px) ────────────────────────
const screenCSS = `
*{margin:0;padding:0;box-sizing:border-box}
.screen{width:440px;height:956px;background:${C.surface1};font-family:${SANS};
  -webkit-font-smoothing:antialiased;color:${C.ink700};overflow:hidden;position:relative;display:flex;flex-direction:column}
.sbar{height:52px;background:${C.ink900};display:flex;align-items:center;justify-content:space-between;
  padding:0 28px 0 30px;color:#fff;flex:none}
.time{font-size:16px;font-weight:700;letter-spacing:.3px}
.sb-right{display:flex;align-items:center;gap:7px}
.batt{width:25px;height:12px;border:1.4px solid #fff;border-radius:3px;position:relative;padding:1.5px}
.batt::after{content:'';position:absolute;right:-3px;top:3.5px;width:2px;height:5px;background:#fff;border-radius:0 1px 1px 0}
.batt span{display:block;height:100%;width:80%;background:#fff;border-radius:1px}
.hdr{background:${C.ink900};display:flex;align-items:center;gap:12px;padding:6px 18px 16px;flex:none}
.hicon{width:34px;height:34px;border-radius:9px;background:#ffffff14;display:flex;align-items:center;justify-content:center}
.hicon.sm{background:transparent;width:28px}
.htxt{flex:1}
.htitle{font-size:19px;font-weight:700;color:#F5F5F6;line-height:1.15}
.hsub{font-size:11.5px;color:#B7BAC1;margin-top:1px}
.ochip{display:flex;align-items:center;gap:6px;font-size:11px;font-weight:600;color:${C.success};
  background:${C.success}2e;border:1px solid ${C.success}66;border-radius:20px;padding:5px 10px}
.ochip .dot{width:7px;height:7px;border-radius:50%;background:${C.success}}
.body{flex:1;overflow:hidden;padding:16px 16px 0}
.sect{font-size:14.5px;font-weight:700;color:${C.ink700};margin:16px 2px 9px}
.sect:first-child{margin-top:2px}

/* gold rates banner */
.rates{background:linear-gradient(135deg,${C.ink900},${C.ink800});border-radius:16px;
  padding:13px 16px;display:flex;align-items:center;gap:13px;box-shadow:0 6px 16px ${C.ink900}33}
.rates-ic{width:38px;height:38px;border-radius:9px;background:${C.gold500}2e;display:flex;align-items:center;justify-content:center;flex:none}
.rates-row{flex:1;display:flex;align-items:center;justify-content:space-evenly}
.ritem{text-align:center}
.rk{font-size:10px;font-weight:600;color:#ffffff99;letter-spacing:.5px}
.rv{font-size:14px;font-weight:700;color:#fff;margin-top:2px}
.rsep{width:1px;height:28px;background:#ffffff1f}

/* quick actions */
.qa-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:9px}
.qa{background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:12px 4px 10px;
  display:flex;flex-direction:column;align-items:center;gap:7px}
.qa-ic{width:40px;height:40px;border-radius:11px;background:${C.gold500}24;display:flex;align-items:center;justify-content:center}
.qa-t{font-size:11px;font-weight:600;color:${C.ink700}}

/* stat tiles */
.stat-grid{display:grid;grid-template-columns:1fr 1fr;gap:9px}
.stat{background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:13px 14px}
.stat.full{margin-top:9px;background:linear-gradient(135deg,#fff,${C.gold50})}
.stat-top{display:flex;align-items:center;justify-content:space-between;font-size:11.5px;color:${C.ink500};font-weight:500}
.stat-ic{width:24px;height:24px;border-radius:7px;display:flex;align-items:center;justify-content:center}
.stat-v{font-size:19px;font-weight:700;color:${C.ink700};margin-top:9px;letter-spacing:-.3px}
.stat-v.big{font-size:24px;color:${C.gold800}}

/* cards */
.card{background:#fff;border:1px solid ${C.ink100};border-radius:14px;margin-top:11px;overflow:hidden}
.card-h{display:flex;align-items:center;gap:9px;padding:13px 14px}
.ci{width:28px;height:28px;border-radius:7px;display:flex;align-items:center;justify-content:center}
.card-t{font-size:13.5px;font-weight:700;color:${C.ink700}}
.card-div{height:1px;background:${C.ink100}}
.card-div2{height:1px;background:${C.ink100};margin:9px 0}
.card-b{padding:12px 14px}
.drow{display:flex;align-items:center;padding:7px 0}
.dl{flex:4;font-size:13px;font-weight:600;color:${C.ink700}}
.dm{flex:3;font-size:11px;color:${C.ink500}}
.dt{font-size:13px;font-weight:700}

/* billing */
.cust{display:flex;align-items:center;gap:12px;background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:12px 14px}
.ava{width:42px;height:42px;border-radius:12px;background:linear-gradient(135deg,${C.gold500},${C.gold700});
  color:#fff;font-weight:700;font-size:18px;display:flex;align-items:center;justify-content:center;font-family:${SERIF}}
.ava.sm{width:38px;height:38px;border-radius:11px;font-size:16px}
.cust-x{flex:1}
.cust-n{font-size:14.5px;font-weight:700;color:${C.ink700}}
.cust-m{font-size:11.5px;color:${C.ink500};margin-top:2px}
.cust-tag{font-size:11px;font-weight:600;color:${C.gold700};background:${C.gold50};border:1px solid ${C.gold200};border-radius:20px;padding:5px 11px}
.li{display:flex;align-items:center;gap:11px;padding:9px 0}
.li+.li{border-top:1px solid ${C.ink100}}
.li-ic{width:32px;height:32px;border-radius:9px;background:${C.gold500}1f;display:flex;align-items:center;justify-content:center;flex:none}
.li-x{flex:1}
.li-n{font-size:13px;font-weight:700;color:${C.ink700}}
.li-m{font-size:11px;color:${C.ink500};margin-top:2px}
.li-a{font-size:13.5px;font-weight:700;color:${C.ink700}}
.tot .trow{display:flex;justify-content:space-between;font-size:13px;color:${C.ink500};padding:6px 0}
.tot .trow span:last-child{font-weight:600;color:${C.ink700}}
.tot-div{height:1px;background:${C.ink100};margin:7px 0}
.trow.grand{padding:4px 0}
.trow.grand span{font-size:18px;font-weight:700;color:${C.ink700}}
.trow.grand span:last-child{color:${C.gold800}}
.pay{display:flex;align-items:center;gap:8px;margin-top:13px}
.pchip{display:flex;align-items:center;gap:6px;font-size:12px;font-weight:600;color:${C.ink500};
  background:${C.surface2};border:1px solid ${C.ink100};border-radius:10px;padding:8px 12px}
.pchip.on{background:linear-gradient(135deg,${C.ink800},${C.ink900});color:#fff;border-color:transparent}
.pgap{flex:1}
.pbal{text-align:right}
.pbal-l{font-size:10.5px;color:${C.ink500}}
.pbal-v{font-size:16px;font-weight:700;color:${C.success}}
.cta{margin:14px 0 6px;background:linear-gradient(135deg,${C.gold400},${C.gold600});color:#3a2c0d;
  border-radius:14px;height:52px;display:flex;align-items:center;justify-content:center;gap:9px;
  font-size:15px;font-weight:700;box-shadow:0 8px 18px ${C.gold600}40}
.note{display:flex;align-items:flex-start;gap:8px;font-size:11.5px;color:${C.ink500};padding:4px 4px;line-height:1.4}
.note svg{flex:none;margin-top:1px}

/* inventory + search */
.searchbar{display:flex;align-items:center;gap:10px;background:#fff;border:1px solid ${C.ink100};
  border-radius:13px;padding:13px 14px;font-size:13px;color:${C.ink400};font-weight:500}
.fchips{display:flex;gap:8px;margin:12px 0 4px;overflow:hidden}
.fchip{font-size:12px;font-weight:600;color:${C.ink500};background:#fff;border:1px solid ${C.ink100};border-radius:20px;padding:7px 14px;white-space:nowrap}
.fchip.on{background:${C.ink900};color:#fff;border-color:transparent}
.inv-list{margin-top:10px}
.inv{display:flex;align-items:center;gap:12px;background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:12px 14px;margin-bottom:9px}
.inv-ic{width:38px;height:38px;border-radius:11px;background:${C.gold500}1f;display:flex;align-items:center;justify-content:center;flex:none}
.inv-x{flex:1;min-width:0}
.inv-n{font-size:13.5px;font-weight:700;color:${C.ink700}}
.inv-meta{display:flex;align-items:center;gap:6px;font-size:11px;color:${C.ink500};margin-top:3px}
.kchip{font-size:10px;font-weight:700;color:${C.gold700};background:${C.gold50};border:1px solid ${C.gold200};border-radius:5px;padding:1px 6px}
.inv-r{text-align:right;flex:none}
.inv-p{font-size:13px;font-weight:700;color:${C.ink700}}
.qbadge{font-size:10.5px;font-weight:600;color:${C.success};background:${C.successSoft};border-radius:6px;padding:2px 8px;margin-top:5px;display:inline-block}
.lowbadge{font-size:10.5px;font-weight:700;color:${C.danger};background:${C.dangerSoft};border-radius:6px;padding:2px 8px;margin-top:5px;display:inline-block}

/* rates screen */
.big-rates{justify-content:space-between}
.rk2{font-size:12px;font-weight:700;color:${C.gold300};letter-spacing:1.5px}
.rdate{font-size:11px;color:#ffffff88;margin-top:4px}
.rates-ic.lg{width:44px;height:44px}
.rate-grid{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:13px}
.rate{background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:15px 16px}
.rate.wide{margin-top:10px;display:flex;align-items:center;gap:14px;background:linear-gradient(135deg,#fff,${C.ink50})}
.rate.wide .rate-v{flex:1}
.rate-k{font-size:12.5px;font-weight:700;color:${C.ink600};display:flex;flex-direction:column}
.rate.wide .rate-k{flex-direction:row;align-items:baseline;gap:8px}
.rate-u{font-size:10px;font-weight:500;color:${C.ink400};margin-top:3px}
.rate-v{font-size:22px;font-weight:700;color:${C.ink700};margin-top:9px;letter-spacing:-.5px}
.rate.wide .rate-v{margin-top:0}
.rate-d{display:flex;align-items:center;gap:4px;font-size:12px;font-weight:700;margin-top:7px}
.rate.wide .rate-d{margin-top:0}

/* customers */
.csum-row{display:flex;gap:9px;margin-top:12px}
.csum{flex:1;background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:14px 6px;text-align:center}
.csum-v{font-size:18px;font-weight:700;letter-spacing:-.3px}
.csum-l{font-size:11px;color:${C.ink500};margin-top:4px}
.cu{display:flex;align-items:center;gap:12px;background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:11px 14px;margin-bottom:9px}
.cu-x{flex:1}
.cu-n{font-size:13.5px;font-weight:700;color:${C.ink700}}
.cu-m{font-size:11.5px;color:${C.ink500};margin-top:2px}
.cu-clear{font-size:11px;font-weight:700;color:${C.success};background:${C.successSoft};border-radius:8px;padding:6px 12px}
.cu-due{font-size:12px;font-weight:700;color:${C.danger};background:${C.dangerSoft};border-radius:8px;padding:6px 12px}

/* reports */
.period{display:inline-flex;align-items:center;gap:8px;background:#fff;border:1px solid ${C.ink100};border-radius:20px;padding:9px 14px;font-size:13px;font-weight:600;color:${C.ink700};margin-bottom:4px}
.rstat-row{display:flex;gap:10px;margin-top:12px}
.rstat{flex:1;background:#fff;border:1px solid ${C.ink100};border-radius:14px;padding:13px;display:flex;align-items:center;gap:11px}
.rstat-ic{width:34px;height:34px;border-radius:10px;display:flex;align-items:center;justify-content:center;flex:none}
.rstat-l{font-size:11px;color:${C.ink500}}
.rstat-v{font-size:16.5px;font-weight:700;margin-top:3px;letter-spacing:-.3px}
.chart{height:120px;display:flex;align-items:flex-end;gap:10px;padding-top:6px}
.bar{flex:1;background:${C.gold300};border-radius:6px 6px 0 0;min-height:8px}
.chart-x{display:flex;gap:10px;margin-top:8px}
.chart-x span{flex:1;text-align:center;font-size:10px;color:${C.ink400}}
.irow{display:flex;align-items:center;gap:10px}
.iro-ic{width:26px;height:26px;border-radius:7px;display:flex;align-items:center;justify-content:center;flex:none}
.iro-l{flex:1;font-size:13px;color:${C.ink500}}
.iro-v{font-size:13.5px;font-weight:700;color:${C.ink700}}
`;

function screenHtml(s){
  return `<div class="screen">
    ${statusBar()}
    ${header(s.title, s.subtitle)}
    <div class="body">${s.body()}</div>
  </div>`;
}

// ── Page wrappers ──────────────────────────────────────────────────────────
function pageShell(w,h,bodyCSS,bodyHtml){
  return `<!doctype html><html><head><meta charset="utf-8"><style>
  html,body{margin:0;padding:0}
  body{width:${w}px;height:${h}px;overflow:hidden}
  ${screenCSS}
  ${bodyCSS}
  </style></head><body>${bodyHtml}</body></html>`;
}

const luxeBg = `radial-gradient(120% 80% at 50% -10%, ${C.gold900}cc 0%, transparent 55%),
  radial-gradient(90% 60% at 85% 12%, ${C.gold700}40 0%, transparent 50%),
  linear-gradient(160deg, #14161c 0%, ${C.ink900} 45%, #070809 100%)`;

function headlineBlock(s, scale){
  const f = px => Math.round(px*scale);
  return `<div class="hl" style="padding:0 ${f(70)}px">
    <div class="eyebrow" style="font-size:${f(20)}px;letter-spacing:${f(4)}px;margin-bottom:${f(18)}px">${s.eyebrow}</div>
    <div class="head" style="font-size:${f(58)}px;line-height:1.08">${s.h[0]}<span class="g">${s.h[1]}</span>${s.h[2]}</div>
    <div class="sub" style="font-size:${f(26)}px;margin-top:${f(20)}px;line-height:1.4">${s.sub}</div>
  </div>`;
}
const headlineCSS = `
  .hl{text-align:center;color:#fff}
  .eyebrow{font-weight:700;color:${C.gold400};text-transform:uppercase}
  .head{font-family:${SERIF};font-weight:700;color:#F7F5F2}
  .head .g{color:${C.gold400};font-style:italic}
  .sub{color:#C7C2B8;font-weight:400;max-width:88%;margin-left:auto;margin-right:auto}
`;

// Play Store: clean phone, 1080x1920
function playPage(s){
  const W=1080,H=1920, scale=1.0;
  const SCALE=1.5; // phone screen logical 440 -> 660
  const sw=Math.round(440*SCALE), sh=Math.round(956*SCALE);
  const css = `
    body{background:${luxeBg};font-family:${SANS};position:relative}
    body::before{content:'';position:absolute;inset:0;background:
      radial-gradient(2px 2px at 18% 30%, #ffffff55, transparent),
      radial-gradient(2px 2px at 82% 22%, ${C.gold200}66, transparent),
      radial-gradient(1.5px 1.5px at 70% 60%, #ffffff33, transparent),
      radial-gradient(1.5px 1.5px at 25% 70%, ${C.gold300}55, transparent);}
    ${headlineCSS}
    .top{padding-top:120px}
    .phone{position:absolute;left:50%;bottom:-70px;transform:translateX(-50%);
      width:${sw+24}px;border-radius:60px;padding:12px;background:linear-gradient(150deg,#3a3d44,#15171c 40%,#2c2f36);
      box-shadow:0 40px 90px rgba(0,0,0,.55), 0 0 0 1px ${C.gold500}30, 0 0 60px ${C.gold600}25;}
    .phone-inner{border-radius:48px;overflow:hidden;background:#000}
    .screen{transform:scale(${SCALE});transform-origin:top left;width:440px;height:956px}
    .screen-wrap{width:${sw}px;height:${sh}px;overflow:hidden}
  `;
  const body = `<div class="top">${headlineBlock(s, scale)}</div>
    <div class="phone"><div class="phone-inner"><div class="screen-wrap">${screenHtml(s)}</div></div></div>`;
  return pageShell(W,H,css,body);
}

// Apple: realistic iPhone 16 Pro Max frame, 1320x2868 — FULL device in frame
function applePage(s){
  const W=1320,H=2868;
  const SCALE=2.16; // 440 -> 950 screen width
  const sw=Math.round(440*SCALE), sh=Math.round(956*SCALE);
  const bezel=18, pad=7;
  const css = `
    body{background:${luxeBg};font-family:${SANS};position:relative}
    body::before{content:'';position:absolute;inset:0;background:
      radial-gradient(3px 3px at 16% 18%, #ffffff55, transparent),
      radial-gradient(3px 3px at 84% 14%, ${C.gold200}66, transparent),
      radial-gradient(2px 2px at 72% 9%, #ffffff33, transparent),
      radial-gradient(2px 2px at 22% 12%, ${C.gold300}55, transparent);}
    /* soft platform glow so the phone separates from the dark background */
    .glow{position:absolute;left:50%;top:1560px;transform:translateX(-50%);
      width:1180px;height:1180px;border-radius:50%;
      background:radial-gradient(closest-side, ${C.gold600}33, transparent 70%);filter:blur(20px)}
    ${headlineCSS}
    .top{padding-top:140px}
    .device{position:absolute;left:50%;top:560px;transform:translateX(-50%);
      padding:${pad}px;border-radius:98px;
      background:linear-gradient(135deg,#c4c8cd 0%,#7c8085 13%,#34373c 30%,#1b1d21 50%,#34373c 70%,#85898e 87%,#cdd1d6 100%);
      box-shadow:0 60px 130px rgba(0,0,0,.7), 0 0 0 1px rgba(0,0,0,.5),
        0 0 100px ${C.gold600}2e, inset 0 0 4px rgba(255,255,255,.5);}
    /* titanium side buttons */
    .device::before{content:'';position:absolute;left:-5px;top:430px;width:6px;height:200px;border-radius:4px;
      background:linear-gradient(90deg,#9b9fa4,#3a3d42);box-shadow:-1px 0 2px rgba(0,0,0,.4)}
    .device::after{content:'';position:absolute;right:-5px;top:520px;width:6px;height:300px;border-radius:4px;
      background:linear-gradient(270deg,#9b9fa4,#3a3d42);box-shadow:1px 0 2px rgba(0,0,0,.4)}
    .frame{padding:${bezel}px;border-radius:91px;background:#040405;position:relative}
    .frame-inner{border-radius:60px;overflow:hidden;background:#000;position:relative;width:${sw}px;height:${sh}px}
    .screen{transform:scale(${SCALE});transform-origin:top left;width:440px;height:956px}
    /* Dynamic Island */
    .island{position:absolute;top:26px;left:50%;transform:translateX(-50%);
      width:250px;height:72px;background:#000;border-radius:40px;z-index:5;
      display:flex;align-items:center;justify-content:flex-end;padding-right:26px;
      box-shadow:0 1px 2px rgba(255,255,255,.06)}
    .island::after{content:'';width:16px;height:16px;border-radius:50%;
      background:radial-gradient(circle at 35% 30%, #18323f, #06090c);box-shadow:inset 0 0 4px #2b4a5e}
    /* home indicator */
    .home{position:absolute;bottom:18px;left:50%;transform:translateX(-50%);
      width:34%;height:10px;border-radius:6px;background:rgba(20,22,28,.78);z-index:6}
  `;
  const body = `<div class="glow"></div>
    <div class="top">${headlineBlock(s, 1.18)}</div>
    <div class="device"><div class="frame"><div class="frame-inner">
      <div class="island"></div>${screenHtml(s)}<div class="home"></div>
    </div></div></div>`;
  return pageShell(W,H,css,body);
}

// Feature graphic 1024x500
function featurePage(){
  const W=1024,H=500;
  const SCALE=0.46; const sw=Math.round(440*SCALE), sh=Math.round(956*SCALE);
  const css=`
    body{background:${luxeBg};font-family:${SANS};position:relative;display:flex;align-items:center}
    body::before{content:'';position:absolute;inset:0;background:
      radial-gradient(2px 2px at 20% 30%, #ffffff55, transparent),
      radial-gradient(2px 2px at 60% 20%, ${C.gold200}66, transparent),
      radial-gradient(1.5px 1.5px at 40% 75%, ${C.gold300}55, transparent);}
    .fg{display:flex;align-items:center;width:100%;height:100%;padding:0 64px;position:relative;z-index:2}
    .fg-left{flex:1;color:#fff}
    .badge{display:flex;align-items:center;gap:18px;margin-bottom:22px}
    .badge img{width:74px;height:74px;border-radius:18px;box-shadow:0 8px 24px rgba(0,0,0,.5)}
    .wm{font-family:${SERIF};font-weight:700;font-size:40px;color:#F7F5F2;line-height:1}
    .wm small{display:block;font-family:${SANS};font-size:13px;letter-spacing:4px;color:${C.gold400};font-weight:700;margin-top:7px}
    .fg-h{font-family:${SERIF};font-size:54px;line-height:1.05;font-weight:700;color:#fff}
    .fg-h .g{color:${C.gold400};font-style:italic}
    .fg-sub{font-size:20px;color:#C7C2B8;margin-top:16px;max-width:560px;line-height:1.4}
    .chips{display:flex;gap:10px;margin-top:24px;flex-wrap:wrap}
    .chip{font-size:14px;font-weight:600;color:${C.gold200};border:1px solid ${C.gold500}66;background:${C.gold500}14;border-radius:30px;padding:8px 16px}
    .fg-right{width:330px;display:flex;justify-content:center;align-items:center;position:relative}
    .phone{padding:8px;border-radius:36px;background:linear-gradient(150deg,#3a3d44,#15171c 40%,#2c2f36);
      box-shadow:0 30px 70px rgba(0,0,0,.55),0 0 0 1px ${C.gold500}30,0 0 50px ${C.gold600}30;transform:rotate(4deg)}
    .phone-inner{border-radius:30px;overflow:hidden;background:#000}
    .screen{transform:scale(${SCALE});transform-origin:top left;width:440px;height:956px}
    .screen-wrap{width:${sw}px;height:${sh}px;overflow:hidden}
  `;
  const body=`<div class="fg">
    <div class="fg-left">
      <div class="badge"><img src="${LOGO}"><div class="wm">Jewellery Manager<small>BY ASSAN JEWEL</small></div></div>
      <div class="fg-h">The complete POS for <span class="g">modern jewellers</span></div>
      <div class="fg-sub">Billing, inventory, live gold rates, customer ledgers &amp; profit reports — online or fully offline.</div>
      <div class="chips"><span class="chip">Smart Billing</span><span class="chip">Inventory</span><span class="chip">Gold Rates</span><span class="chip">Khata / Udhaar</span><span class="chip">Reports</span></div>
    </div>
    <div class="fg-right"><div class="phone"><div class="phone-inner"><div class="screen-wrap">${screenHtml(SCREENS[0])}</div></div></div></div>
  </div>`;
  return pageShell(W,H,css,body);
}

// ── Emit ───────────────────────────────────────────────────────────────────
const out=[];
SCREENS.forEach((s,i)=>{
  const n=String(i+1).padStart(2,'0');
  fs.writeFileSync(path.join(HTML,`play_${n}.html`), playPage(s));
  fs.writeFileSync(path.join(HTML,`apple_${n}.html`), applePage(s));
  out.push(`play_${n}`,`apple_${n}`);
});
fs.writeFileSync(path.join(HTML,`feature.html`), featurePage());
out.push('feature');
console.log('Generated: '+out.join(', '));
