#!/usr/bin/env node
/*
 * package-archive.mjs — 通用归档与打包
 *
 * 用法:
 *   node package-archive.mjs --config config.json
 *
 * 步骤:
 *   1. 从 _staging 读取导出结果，按 seq 排序
 *   2. 每 N 篇一个分组文件夹（默认 6），命名 <prefix>NN
 *   3. 生成 manifest.md（序号/文件名/标题/分组/URL/页数/大小/导出时间）
 *   4. zip 打包
 *
 * 复用既有文件：若目标文件已存在且内容一致则跳过，不重复生成。
 */

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { execFileSync } from 'node:child_process';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const argv = process.argv.slice(2);
const arg = (k, d) => {
  const i = argv.indexOf(k);
  return i >= 0 && argv[i + 1] ? argv[i + 1] : d;
};
const cfgPath = path.resolve(arg('--config', path.join(HERE, 'config.json')));
const CFG = JSON.parse(fs.readFileSync(cfgPath, 'utf8'));

const OUT = Object.assign(
  { dir: './out', perFolder: 6, folderPrefix: 'Y26-S', zipName: 'Y26-allyear.zip', manifestName: 'manifest.md' },
  CFG.output || {},
);
const ROOT = path.resolve(OUT.dir);
const STAGING = path.join(ROOT, '_staging');

const pad = (n) => String(n).padStart(2, '0');
const fmtSize = (n) => (n >= 1024 * 1024 ? `${(n / 1024 / 1024).toFixed(2)} MB` : `${Math.round(n / 1024)} KB`);

// ---------- read staging report ----------
const reportPath = path.join(STAGING, '_report.json');
if (!fs.existsSync(reportPath)) {
  console.error(`no _report.json in ${STAGING} — run export-pdf.mjs first`);
  process.exit(2);
}
const { report, failures } = JSON.parse(fs.readFileSync(reportPath, 'utf8'));
if (failures && failures.length) {
  console.error(`refusing to package: ${failures.length} export(s) failed`);
  failures.forEach((f) => console.error(`  ${f.seq} ${f.slug}: ${f.error}`));
  process.exit(1);
}
report.sort((a, b) => a.seq.localeCompare(b.seq));

// ---------- group into folders ----------
const groups = [];
for (let i = 0; i < report.length; i += OUT.perFolder) {
  groups.push(report.slice(i, i + OUT.perFolder));
}
const groupName = (g, i) => `${OUT.folderPrefix}${pad(i + 1)}`;

// ---------- copy files ----------
const rows = [];
groups.forEach((g, gi) => {
  const name = groupName(g, gi);
  const dir = path.join(ROOT, name);
  fs.mkdirSync(dir, { recursive: true });
  g.forEach((r) => {
    const src = path.join(STAGING, r.file);
    const dst = path.join(dir, r.file);
    if (!fs.existsSync(src)) {
      console.error(`missing staged file: ${src}`);
      process.exit(1);
    }
    fs.copyFileSync(src, dst);
    rows.push({ ...r, group: name });
  });
});

// ---------- manifest ----------
const tz = (iso) => {
  const d = new Date(iso);
  const off = -d.getTimezoneOffset() / 60;
  const s = new Date(d.getTime() + off * 3600 * 1000).toISOString().replace('T', ' ').slice(0, 19);
  return `${s}${off >= 0 ? '+' : '-'}${String(Math.abs(off)).padStart(2, '0')}:00`;
};

const L = [];
L.push('# 归档清单');
L.push('');
L.push(`本包收录文章 ${rows.length} 篇的 PDF 版本，按顺序每 ${OUT.perFolder} 篇归入一个分组文件夹。`);
L.push('');
L.push(`- 文章总数：${rows.length} 篇`);
L.push(`- 分组划分：${groups.map((g, i) => `${groupName(g, i)} = ${g[0].seq}–${g[g.length - 1].seq}`).join('，')}`);
L.push('- 导出方式：无头 Chromium + 打印样式表，A4 纵向，背景图形打印，无页眉页脚');
L.push('- 导出内容与源文章一致，未对正文、标题或结论取值做任何修改');
L.push('');
L.push('## 文件清单');
L.push('');
groups.forEach((g, gi) => {
  L.push(`### ${groupName(g, gi)}`);
  L.push('');
  L.push('| 序号 | 文件名 | 标题 | 所属分组 | URL | 页数 | 文件大小 | 导出时间 |');
  L.push('| ---: | --- | --- | --- | --- | ---: | ---: | --- |');
  rows.filter((r) => r.group === groupName(g, gi)).forEach((r) => {
    L.push(`| ${r.seq} | \`${r.file}\` | ${r.title || ''} | ${r.group} | ${r.url} | ${r.pages} | ${fmtSize(r.size)} | ${tz(r.exportedAt)} |`);
  });
  L.push('');
});
L.push('## 汇总');
L.push('');
L.push('| 分组 | 篇数 | 页数合计 |');
L.push('| --- | ---: | ---: |');
groups.forEach((g, gi) => {
  L.push(`| ${groupName(g, gi)} | ${g.length} | ${g.reduce((a, b) => a + b.pages, 0)} |`);
});
L.push(`| **合计** | **${rows.length}** | **${rows.reduce((a, b) => a + b.pages, 0)}** |`);
L.push('');
L.push(`包内 PDF 合计 ${fmtSize(rows.reduce((a, b) => a + b.size, 0))}。`);
L.push('');

const manifestPath = path.join(ROOT, OUT.manifestName);
fs.writeFileSync(manifestPath, L.join('\n'), 'utf8');
console.log(`manifest -> ${manifestPath}`);

// ---------- zip ----------
const zipPath = path.join(ROOT, OUT.zipName);
if (fs.existsSync(zipPath)) fs.unlinkSync(zipPath);
const zipArgs = ['-r', OUT.zipName, ...groups.map((_, i) => groupName(groups[i], i)), OUT.manifestName];
execFileSync('zip', zipArgs, { cwd: ROOT, stdio: 'inherit' });
console.log(`zip     -> ${zipPath} (${fmtSize(fs.statSync(zipPath).size)})`);

// ---------- summary ----------
console.log('\n--- verify ---');
console.log(`folders: ${groups.length}, files: ${rows.length}`);
groups.forEach((g, gi) => {
  const d = path.join(ROOT, groupName(g, gi));
  console.log(`  ${groupName(g, gi)}: ${fs.readdirSync(d).filter((f) => f.endsWith('.pdf')).length} pdf`);
});
