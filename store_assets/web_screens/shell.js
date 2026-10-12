/* Wraps <main id="screen"> in the desktop shell (AppHeader + AppSidebar +
 * AppFooter). Usage on <body>: data-active="Jewellery Items" (menu title to
 * highlight) and data-open="Inventory,Sales" (sidebar sections expanded). */
(function () {
  const DEMO = { user: 'Hamza Saleem', initials: 'HS', role: 'Owner' };
  const MENU = [
    { item: ['dashboard', 'Dashboard'] },
    { sec: 'Sales', icon: 'point_of_sale', items: [
      ['receipt_long', 'Sales History'], ['payments', 'Payments'],
      ['swap_horiz', 'Gold Exchange'], ['workspace_premium', 'Old Gold Purchase']] },
    { sec: 'Inventory', icon: 'inventory_2', items: [
      ['diamond', 'Jewellery Items'], ['category', 'Categories'], ['qr_code_2', 'Tags / Barcode'],
      ['history', 'Inventory Logs'], ['attach_money', 'Gold Rates']] },
    { sec: 'Customers', icon: 'groups', items: [['person', 'Customer List']] },
    { sec: 'Work', icon: 'handyman', items: [
      ['build', 'Repairs'], ['design_services', 'Custom Orders'], ['precision_manufacturing', 'Karigars']] },
    { sec: 'Finance', icon: 'account_balance_wallet', items: [['money_off', 'Expenses'], ['bar_chart', 'Reports']] },
    { sec: 'Settings', icon: 'settings', items: [['person', 'Users'], ['storefront', 'Shop Settings']] },
    { sec: 'Plan Management', icon: 'card_membership', items: [['subscriptions', 'Subscription']] },
  ];

  const body = document.body;
  const active = body.dataset.active || 'Dashboard';
  const open = (body.dataset.open || '').split(',').map(s => s.trim());
  const row = (icon, title, ind) => {
    const sel = title === active;
    return `<div class="row${ind ? ' ind' : ''}${sel ? ' sel' : ''}"><i class="${sel ? 'mir' : 'mio'}">${icon}</i>${title}</div>`;
  };
  let menu = '';
  for (const m of MENU) {
    if (m.item) { menu += row(m.item[0], m.item[1], false); continue; }
    const has = m.items.some(i => i[1] === active);
    const isOpen = open.includes(m.sec) || has;
    menu += `<div class="sec${isOpen ? ' open' : ''}${has ? ' has' : ''}"><i class="mio">${m.icon}</i><span class="tt">${m.sec}</span><i class="mir chev">chevron_right</i></div>`;
    if (isOpen) menu += m.items.map(i => row(i[0], i[1], true)).join('');
    menu += '<div class="sgap"></div>';
  }

  const screen = document.getElementById('screen');
  const app = document.createElement('div');
  app.className = 'app';
  app.innerHTML = `
  <div class="hdr">
    <div class="logo-a">A</div><div class="wm">Assan Jewel</div>
    <div class="cmd"><i class="mir" style="font-size:16px">search</i><span class="ph">Search anything…</span><span class="kbd">⌘</span><span class="kbd">K</span></div>
    <div class="sp"></div>
    <div class="sync"><span class="dot"></span>Online</div>
    <div class="newsale"><i class="mir">add</i>New Sale</div>
    <div class="uchip"><div class="av">${DEMO.initials}</div><div><div class="n">${DEMO.user}</div><div class="r">${DEMO.role}</div></div></div>
  </div>
  <div class="mid">
    <div class="side">
      <div class="brand"><div class="logo-a">A</div><span class="lbl">Workspace</span><i class="mi" style="color:var(--onInkMedium)">chevron_left</i></div>
      <div class="menu">${menu}</div>
      <div class="sfoot">
        <div class="ucard"><div class="av2">${DEMO.initials}</div><div><div class="n">${DEMO.user}</div><div class="r">${DEMO.role}</div></div></div>
        <div class="logout"><i class="mir">logout</i>Sign out</div>
      </div>
    </div>
    <div class="content"></div>
  </div>
  <div class="ftr">
    <span class="c">© 2026 GOFTECH</span><span class="vr"></span><span class="pw">Powered by GOFTECH</span><span class="sp"></span>
    <span class="it"><i class="mio">call</i>+92 335 5265622<span class="d3"></span>+92 339 4683250</span>
    <span class="it"><i class="mir">alternate_email</i>info@goftechsolutions.com</span>
    <span class="it"><i class="mio">place</i>F-2, Second Floor, Near Mini Minor, Sector C PWD</span>
  </div>`;
  app.querySelector('.content').appendChild(screen);
  body.appendChild(app);
})();
