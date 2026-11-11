#!/usr/bin/env node
// lovely-mermaid stdin/stdout wrapper for render-markdown-mermaid.nvim.
// Reads mermaid source on stdin, prints Unicode art on stdout.
// Extra CLI args from the nvim plugin are ignored.
//
// The package is installed globally (npm install -g lovely-mermaid, done
// automatically by the plugin's config hook in editor.lua). Node does not
// resolve bare specifiers from the global node_modules, so anchor a require()
// at the global root reported by npm.
import { execFileSync } from 'node:child_process';
import { existsSync } from 'node:fs';
import { join } from 'node:path';
import { createRequire } from 'node:module';

const globalRoot = execFileSync('npm', ['root', '-g'], { encoding: 'utf8' }).trim();

if (process.argv.includes('--check')) {
  process.exit(existsSync(join(globalRoot, 'lovely-mermaid')) ? 0 : 1);
}

if (!existsSync(join(globalRoot, 'lovely-mermaid'))) {
  console.error(`lovely-mermaid not found in ${globalRoot}; run: npm install -g lovely-mermaid`);
  process.exit(1);
}

const { render, sourceBox } = createRequire(join(globalRoot, 'probe.js'))('lovely-mermaid');

const chunks = [];
for await (const chunk of process.stdin) chunks.push(chunk);
const src = Buffer.concat(chunks).toString('utf8');

// Width: first positive integer arg, else 110 (matches the old mermaid-term -w 110).
const width = Number(process.argv.find((a) => /^\d+$/.test(a))) || 110;

const art = render(src);
const out = art && art.width <= width ? art : sourceBox(src, width);
process.stdout.write(out.plain.join('\n') + '\n');
