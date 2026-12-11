#!/usr/bin/env node
/*
 * export-pdf.mjs — 通用 PDF 导出器
 *
 * 用法:
 *   node export-pdf.mjs --config config.json [--only 1,2,3] [--out <dir>]
 *
 * 特点:
 *   - 完全由 config.json 驱动，不绑定任何特定站点 / CMS / CSS 类名
 *   - 站点若已有 @media print 规则，优先用站点自己的；否则注入 print-default.css 兜底
 *   - 每篇导出后做前置断言，失败自动重试；失败进清单，不产出占位文件
 *   - 逐页墨迹检测，识别空白页
 *
 * 依赖: playwright, pdfjs-dist, @napi-rs/canvas
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright';
import { getDocument } from 'pdfjs-dist/legacy/build/pdf.mjs';
import { createCanvas } from '@napi-rs/canvas';

const HERE = path.dirname(fileURLToPath(import.meta.url));

// ---------- CLI ----------
const argv = process.argv.slice(2);
const arg = (k, d) => {
  const i = argv.indexOf(k);
  return i >= 0 && argv[i + 1] ? argv[i + 1] : d;
};
const cfgPath = path.resolve(arg('--config', path.join(HERE, 'config.json')));
if (!fs.existsSync(cfgPath)) {
  console.error(`config not found: ${cfgPath}`);
  console.error('copy config.example.json -> config.json and edit it');
  process.exit(2);
}
const CFG = JSON.parse(fs.readFileSync(cfgPath, 'utf8'));

const R = Object.assign(
  {
    format: 'A4',
    printBackground: true,
    displayHeaderFooter: false,
    preferCSSPageSize: true,
    margin: { top: '0', right: '0', bottom: '0', left: '0' },
    viewport: { width: 1280, height: 1400 },
    settleMs: 1200,
    printSettleMs: 600,
    retries: 3,
    minBytes: 20000,
    minBodyChars: 200,
  },
  CFG.render || {},
);
const V = Object.assign(
  { blankInkRatio: 0.002, minPages: 1, expectA4Portrait: true },
  CFG.validation || {},
);
const SEL = Object.assign({ title: 'h1', body: 'article', article: 'article' }, CFG.selectors || {});
const CSS = Object.assign({ overrideCss: null, builtinPrintCss: false, dropPaddingBottom: true }, CFG.css || {});

const onlyArg = arg('--only', null);
const ONLY = onlyArg ? onlyArg.split(',').map((s) => String(parseInt(s, 10)).padStart(2, '0')) : null;
const OUTDIR = path.resolve(arg('--out', path.join(CFG.output?.dir || './out', '_staging')));
fs.mkdirSync(OUTDIR, { recursive: true });

// ---------- stylesheets ----------
const cssChunks = [];
if (CSS.builtinPrintCss) {
  const p = path.join(HERE, 'print-default.css');
  if (fs.existsSync(p)) cssChunks.push(fs.readFileSync(p, 'utf8'));
}
if (CSS.overrideCss) {
  const p = path.resolve(HERE, CSS.overrideCss);
  if (fs.existsSync(p)) cssChunks.push(fs.readFileSync(p, 'utf8'));
  else console.warn(`overrideCss not found, skipped: ${p}`);
}
const INJECT_CSS = cssChunks.join('\n\n');

// ---------- helpers ----------
const pad = (n) => String(n).padStart(2, '0');

function fileName(it) {
  const safe = (it.title || it.slug || 'untitled').replace(/[\\/:*?"<>|]/g, '_');
  return `${pad(it.seq)}_${safe}.pdf`;
}

async function pageCount(file) {
  const data = new Uint8Array(fs.readFileSync(file));
  const doc = await getDocument({ data }).promise;
  return doc.numPages;
}

async function inkProfile(file) {
  const data = new Uint8Array(fs.readFileSync(file));
  const doc = await getDocument({ data }).promise;
  const out = [];
  for (let i = 1; i <= doc.numPages; i++) {
    const pg = await doc.getPage(i);
    const vp = pg.getViewport({ scale: 0.75 });
    const canvas = createCanvas(Math.ceil(vp.width), Math.ceil(vp.height));
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = '#fff';
    ctx.fillRect(0, 0, canvas.width, canvas.height);
    await pg.render({ canvasContext: ctx, viewport: vp, canvas }).promise;
    const d = ctx.getImageData(0, 0, canvas.width, canvas.height).data;
    let ink = 0;
    for (let p = 0; p < d.length; p += 4) {
      if (d[p] < 240 || d[p + 1] < 240 || d[p + 2] < 240) ink++;
    }
    out.push(ink / (canvas.width * canvas.height));
  }
  const vp1 = (await doc.getPage(1)).getViewport({ scale: 1 });
  return { pages: doc.numPages, width: vp1.width, height: vp1.height, ratios: out };
}

/**
 * 把「包裹正文的外层容器」的下内边距归零，消除末尾溢出产生的空白页。
 *
 * 做法：在页面内自上而下找出正文容器的祖先链，其中 padding-bottom 大于
 * 阈值的那些（通常是版心容器）逐一归零。这些容器位于最后一个内容盒之后，
 * 归零不会移动任何文字，只会去掉多余空白。
 *
 * 返回实际被修正的元素数（0 表示没有可修正的目标）。
 */
async function trimTrailingPadding(page, SEL) {
  return page.evaluate((sel) => {
    const body = document.querySelector(sel.body) || document.querySelector(sel.article);
    if (!body) return 0;

    // 收集正文容器及其祖先
    const chain = [];
    for (let el = body; el && el !== document.documentElement; el = el.parentElement) {
      chain.push(el);
    }

    let fixed = 0;
    for (const el of chain) {
      const cs = getComputedStyle(el);
      const pb = parseFloat(cs.paddingBottom) || 0;
      if (pb > 8) {
        el.style.setProperty('padding-bottom', '0px', 'important');
        fixed++;
      }
    }
    return fixed;
  }, SEL);
}

// ---------- run ----------
const browser = await chromium.launch({
  headless: true,
  channel: 'chromium',
  args: ['--no-sandbox'],
});
const ctx = await browser.newContext({ viewport: R.viewport, deviceScaleFactor: 1 });
ctx.setDefaultTimeout(90000);

const report = [];
const failures = [];

for (const it of CFG.items) {
  const seq = pad(it.seq);
  if (ONLY && !ONLY.includes(seq)) continue;

  const url = it.url
    ? (it.url.startsWith('http') ? it.url : (CFG.baseUrl || '').replace(/\/$/, '') + it.url)
    : `${(CFG.baseUrl || '').replace(/\/$/, '')}/${it.slug}/`;
  const out = path.join(OUTDIR, fileName(it));

  let done = false;
  let lastErr = '';

  for (let attempt = 1; attempt <= R.retries && !done; attempt++) {
    const page = await ctx.newPage();
    try {
      const resp = await page.goto(url, { waitUntil: 'load', timeout: 90000 });
      if (!resp || resp.status() !== 200) throw new Error(`HTTP ${resp && resp.status()}`);

      // fonts
      await page.evaluate(async () => { await document.fonts.ready; });
      // images decoded
      await page.evaluate(async () => {
        const imgs = Array.from(document.images);
        await Promise.all(imgs.map((im) =>
          im.complete ? Promise.resolve()
                      : new Promise((r) => { im.onload = im.onerror = r; })));
      });
      await page.waitForTimeout(R.settleMs);

      // freeze animation
      await page.addStyleTag({
        content: `*, *::before, *::after {
          animation: none !important; transition: none !important;
          animation-duration: 0s !important; transition-duration: 0s !important;
        }`,
      });
      await page.waitForTimeout(250);

      // title assertion
      if (it.title !== undefined && SEL.title) {
        const t = ((await page.textContent(SEL.title)) || '').trim();
        if (t !== it.title) throw new Error(`title mismatch: "${t}" != "${it.title}"`);
      }
      // body assertion
      if (SEL.body) {
        const len = await page.evaluate((s) => {
          const el = document.querySelector(s);
          return el ? (el.innerText || '').trim().length : 0;
        }, SEL.body);
        if (len < R.minBodyChars) throw new Error(`body too short: ${len}`);
      }

      await page.emulateMedia({ media: 'print' });
      await page.waitForTimeout(R.printSettleMs);
      if (INJECT_CSS) {
        await page.addStyleTag({ content: INJECT_CSS });
        await page.waitForTimeout(400);
      }

      const pdfOpts = {
        path: out,
        format: R.format,
        printBackground: R.printBackground,
        displayHeaderFooter: R.displayHeaderFooter,
        preferCSSPageSize: R.preferCSSPageSize,
        margin: R.margin,
      };
      await page.pdf(pdfOpts);

      const size = fs.statSync(out).size;
      if (size < R.minBytes) throw new Error(`too small: ${size} bytes`);

      let prof = await inkProfile(out);
      if (prof.pages < V.minPages) throw new Error('0 pages');
      let blank = prof.ratios.map((r, i) => (r < V.blankInkRatio ? i + 1 : null)).filter(Boolean);

      // ── 末尾空白页自动修复 ────────────────────────────────
      // 典型成因：内容容器带较大的 padding-bottom，最后一段贴近页底时
      // 该内边距溢出，多出一张全白页。修法是导出期把末尾容器的下内边距
      // 归零 —— 它位于最后一个内容盒之后，不会移动任何文字。
      if (blank.length && CSS.dropPaddingBottom) {
        const trailing = blank.every((p) => p === prof.pages);
        if (trailing) {
          const trimmed = await trimTrailingPadding(page, SEL);
          if (trimmed) {
            await page.pdf(pdfOpts);
            prof = await inkProfile(out);
            blank = prof.ratios.map((r, i) => (r < V.blankInkRatio ? i + 1 : null)).filter(Boolean);
            console.log(`      (trimmed trailing padding -> ${prof.pages}p)`);
          }
        }
      }
      if (blank.length) throw new Error(`blank page(s): ${blank.join(',')}`);
      if (V.expectA4Portrait) {
        const ratio = prof.width / prof.height;
        if (ratio < 0.66 || ratio > 0.75) throw new Error(`not A4 portrait: ${prof.width}x${prof.height}`);
      }

      report.push({
        seq, slug: it.slug, title: it.title, url, file: path.basename(out),
        pages: prof.pages, size, minInk: +Math.min(...prof.ratios).toFixed(5),
        exportedAt: new Date().toISOString(), attempts: attempt,
      });
      console.log(`OK   ${seq}  ${prof.pages}p  ${(size / 1024).toFixed(0)}KB  ${it.title || it.slug}`);
      done = true;
    } catch (e) {
      lastErr = e.message;
      console.log(`RETRY ${seq} (attempt ${attempt}/${R.retries}): ${lastErr}`);
      try { if (fs.existsSync(out)) fs.unlinkSync(out); } catch {}
      await page.waitForTimeout(1500);
    } finally {
      await page.close();
    }
  }
  if (!done) failures.push({ seq, slug: it.slug, title: it.title, url, error: lastErr });
}

await browser.close();
fs.writeFileSync(path.join(OUTDIR, '_report.json'), JSON.stringify({ report, failures }, null, 1));

console.log(`\nexported=${report.length} failed=${failures.length}`);
if (failures.length) {
  console.log('\nFAILURES:');
  failures.forEach((f) => console.log(`  ${f.seq} ${f.slug}: ${f.error}`));
}
process.exit(failures.length ? 1 : 0);
