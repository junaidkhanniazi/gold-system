/* Renders every desktop-*.html / mobile-*.html in this folder to PNG with
 * headless Chrome, into gold_backend/public/screenshots/.
 *   node render.js            (all)
 *   node render.js dashboard  (only files whose name contains "dashboard") */
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const CHROME = process.env.CHROME || 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const OUT = path.join(__dirname, '..', '..', 'gold_backend', 'public', 'screenshots');
const SIZES = {
  desktop: { w: 1440, h: 900, scale: 1.5 },
  mobile: { w: 390, h: 844, scale: 2.5 },
};

fs.mkdirSync(OUT, { recursive: true });
const filter = process.argv[2] || '';
const files = fs.readdirSync(__dirname)
  .filter(f => /^(desktop|mobile)-.+\.html$/.test(f) && f.includes(filter));

for (const f of files) {
  const s = SIZES[f.split('-')[0]];
  const out = path.join(OUT, f.replace(/\.html$/, '.png'));
  execFileSync(CHROME, [
    '--headless=new', '--disable-gpu', '--hide-scrollbars',
    `--window-size=${s.w},${s.h}`, `--force-device-scale-factor=${s.scale}`,
    '--virtual-time-budget=6000', `--screenshot=${out}`,
    'file:///' + path.join(__dirname, f).replace(/\\/g, '/'),
  ], { stdio: 'ignore' });
  console.log('rendered', path.relative(process.cwd(), out));
}
