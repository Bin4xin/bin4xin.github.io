#!/usr/bin/env node
/**
 * 从 _data/changelog.yml 生成 _includes/CHANGELOG.md
 *
 * 用法：
 *   node scripts/gen-changelog-md.js            # 重新生成 _includes/CHANGELOG.md
 *   node scripts/gen-changelog-md.js --check    # 只比对，不写文件；有差异时退出码 1（给 CI 用）
 *
 * 说明：
 *   - 站点上的 /changelog/ 与这份 Markdown 共用同一个数据源，改 yml 就够了；
 *     这个脚本只负责把 yml 同步成 GitHub 上能直接看的表格。
 *   - YAML 解析交给 Ruby（jekyll 环境自带 psych），不引入任何 npm 依赖。
 *   - 条目可选字段：link / link_label（备注列的链接）、note（备注列的纯文本）、strike（作废，删除线）。
 */

const { execFileSync } = require('child_process');
const { readFileSync, writeFileSync } = require('fs');
const { resolve } = require('path');

const ROOT = resolve(__dirname, '..');
const DATA = resolve(ROOT, '_data/changelog.yml');
const OUT = resolve(ROOT, '_includes/CHANGELOG.md');

const COMMITS = '500+';
const SITE_URL = 'https://bin4xin.github.io/';
const BADGE =
  '![sentrylab build sync and reload.](https://github.com/Bin4xin/bin4xin.github.io/workflows/sentrylab%20build%20sync%20and%20reload./badge.svg)';

const checkOnly = process.argv.includes('--check');

/* ── 读数据 ─────────────────────────────────────────────── */
function loadYears() {
  let json;
  try {
    json = execFileSync(
      'ruby',
      ['-ryaml', '-rjson', '-e', 'puts YAML.load_file(ARGV[0]).to_json', DATA],
      { encoding: 'utf8', maxBuffer: 32 * 1024 * 1024 }
    );
  } catch (e) {
    console.error('[gen-changelog-md] 读取 _data/changelog.yml 失败（需要 ruby + psych）：\n' + e.message);
    process.exit(2);
  }

  const data = JSON.parse(json);
  if (!data || !Array.isArray(data.years)) {
    console.error('[gen-changelog-md] _data/changelog.yml 里找不到 years 数组');
    process.exit(2);
  }
  return data.years;
}

/* ── 整理条目 ───────────────────────────────────────────── */
function collectRows(years) {
  const rows = [];
  let warned = 0;

  years.forEach((y) => {
    const year = String(y.year || '').trim();
    if (!/^\d{4}$/.test(year)) return;

    (y.entries || []).forEach((e) => {
      const [mm, dd] = String(e.date || '').trim().split('/');
      if (!/^\d{1,2}$/.test(mm || '') || !/^\d{1,2}$/.test(dd || '')) {
        warned += 1;
        console.warn(`[gen-changelog-md] 跳过 ${year} 里 date 格式不对的条目：${JSON.stringify(e.date)}`);
        return;
      }
      const month = mm.padStart(2, '0');
      const day = dd.padStart(2, '0');
      rows.push({
        year,
        month,
        day,
        key: Number(year) * 10000 + Number(month) * 100 + Number(day),
        text: String(e.text || '').trim(),
        link: e.link ? String(e.link).trim() : '',
        label: e.link_label ? String(e.link_label).trim() : '',
        note: e.note ? String(e.note).trim() : '',
        strike: e.strike === true,
      });
    });
  });

  return { rows, warned };
}

/* ── 渲染 ───────────────────────────────────────────────── */
const esc = (s) => s.replace(/\|/g, '\\|').replace(/\r?\n/g, ' ');

function remark(row) {
  if (row.strike) return '—';
  const parts = [];
  if (row.note) parts.push(esc(row.note));
  if (row.link) parts.push(`[${esc(row.label || 'Link')}](${row.link})`);
  return parts.length ? parts.join(' · ') : '—';
}

function render(rows) {
  const yms = rows.map((r) => `${r.year}/${r.month}`).sort();
  const start = yms[0];
  const end = yms[yms.length - 1];
  const startYear = start.split('/')[0];
  const endYear = end.split('/')[0];

  const years = [...new Set(rows.map((r) => r.year))].sort((a, b) => Number(b) - Number(a));

  const out = [];
  out.push(
    '<div align="center">',
    '',
    '### 📜 构建历程 · Changelog',
    '',
    `<sub>哨兵博客 (bin4xin.github.io) 完整构建与维护记录 · ${startYear} – ${endYear}</sub>`,
    '',
    '<br>',
    '',
    BADGE,
    '',
    '</div>',
    '',
    '---',
    ''
  );

  years.forEach((year) => {
    out.push(`#### ${year}`, '', '| 日期 | 变更内容 | 备注 |', '|:---|:---|:---|');
    rows
      .filter((r) => r.year === year)
      .sort((a, b) => b.key - a.key) // 日期倒序；同一天保持 yml 里的顺序（sort 稳定）
      .forEach((r) => {
        const text = r.strike ? `~~${esc(r.text)}~~` : esc(r.text);
        out.push(`| ${r.year}/${r.month}/${r.day} | ${text} | ${remark(r)} |`);
      });
    out.push('');
  });

  out.push(
    '---',
    '',
    '<div align="center">',
    '',
    `<sub>共 ${COMMITS} commits · ${start} – ${end} · © <a href="${SITE_URL}">哨兵博客</a></sub>`,
    '',
    '</div>',
    ''
  );

  return out.join('\n');
}

/* ── 主流程 ─────────────────────────────────────────────── */
const { rows, warned } = collectRows(loadYears());
if (!rows.length) {
  console.error('[gen-changelog-md] 没有可用条目，放弃写入');
  process.exit(2);
}

const md = render(rows);

if (checkOnly) {
  let current = '';
  try {
    current = readFileSync(OUT, 'utf8');
  } catch (e) {
    current = '';
  }
  if (current === md) {
    console.log(`[gen-changelog-md] _includes/CHANGELOG.md 已是最新（${rows.length} 条）`);
    process.exit(0);
  }
  console.error(`[gen-changelog-md] _includes/CHANGELOG.md 与 _data/changelog.yml 不一致，请运行：node scripts/gen-changelog-md.js`);
  process.exit(1);
}

writeFileSync(OUT, md, 'utf8');
console.log(
  `[gen-changelog-md] 已写入 _includes/CHANGELOG.md：${rows.length} 条 · ${md.split('\n').length} 行` +
    (warned ? `（跳过 ${warned} 条 date 异常的条目）` : '')
);
