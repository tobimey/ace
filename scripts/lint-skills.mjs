#!/usr/bin/env node
// Static integrity linter for Ace skills under skills/.
// Checks:
//   1. Every skills/<dir>/SKILL.md has valid frontmatter with name === <dir> and non-empty description.
//   2. Every relative Markdown link in skills/**/*.md resolves to an existing file or directory.
//   3. Every skill listed under "## Requires" exists under skills/<name>/SKILL.md.
//   4. Every backticked ace-* skill referenced in skills/ace/SKILL.md or skills/ace/CONTINUE.md exists.
//   5. Max reference depth = 1: no file under skills/ace/shared/ links to another .md file under skills/ace/shared/,
//      and every non-SKILL.md sibling inside a skill folder links only to targets also reachable from that skill's SKILL.md (or templates/ and sibling SKILL.md entry points).
//   6. Parity between disable-model-invocation: true and agents/openai.yaml (allow_implicit_invocation: false).
//   7. Word-count delta vs HEAD for any touched skill under skills/ (warns on net growth).
//   8. Exact parity of YAML workflow blocks between skills/ace-setup/templates/RUNNER_RECIPES.md and docs/RECIPES.md.

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const repoRoot = process.cwd();
const skillsDir = path.join(repoRoot, 'skills');
const errors = [];

function walk(dir) {
  const results = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      results.push(...walk(full));
    } else {
      results.push(full);
    }
  }
  return results;
}

function rel(p) {
  return path.relative(repoRoot, p);
}

function stripCodeFences(content) {
  return content.replace(/```[\s\S]*?```/g, (match) =>
    match.replace(/[^\n]/g, ' ')
  );
}

const skillDirs = fs
  .readdirSync(skillsDir, { withFileTypes: true })
  .filter((d) => d.isDirectory())
  .map((d) => d.name)
  .sort();

const validSkills = new Set(skillDirs);

// 1 & 3. Frontmatter and ## Requires checks
for (const dirName of skillDirs) {
  const skillFile = path.join(skillsDir, dirName, 'SKILL.md');
  if (!fs.existsSync(skillFile)) {
    errors.push(`${rel(path.join(skillsDir, dirName))}: missing SKILL.md`);
    continue;
  }

  const content = fs.readFileSync(skillFile, 'utf8');
  const fmMatch = content.match(/^---\n([\s\S]*?)\n---/);
  if (!fmMatch) {
    errors.push(`${rel(skillFile)}: missing YAML frontmatter`);
  } else {
    const fm = fmMatch[1];
    const nameMatch = fm.match(/^name:\s*(.+)$/m);
    const descMatch = fm.match(/^description:\s*(.+)$/m);
    const name = nameMatch ? nameMatch[1].trim().replace(/^["']|["']$/g, '') : '';
    const desc = descMatch ? descMatch[1].trim().replace(/^["']|["']$/g, '') : '';
    if (name !== dirName) {
      errors.push(`${rel(skillFile)}: frontmatter name "${name}" does not match folder "${dirName}"`);
    }
    if (!desc) {
      errors.push(`${rel(skillFile)}: frontmatter description is empty`);
    }

    // 6. Parity between disable-model-invocation: true and agents/openai.yaml
    const isExplicitOnly = /^disable-model-invocation:\s*true\s*$/m.test(fm);
    const openaiYaml = path.join(skillsDir, dirName, 'agents', 'openai.yaml');
    const hasOpenaiYaml = fs.existsSync(openaiYaml);
    if (isExplicitOnly) {
      if (!hasOpenaiYaml) {
        errors.push(`${rel(skillFile)}: disable-model-invocation: true requires agents/openai.yaml with allow_implicit_invocation: false`);
      } else {
        const yamlContent = fs.readFileSync(openaiYaml, 'utf8');
        if (!/allow_implicit_invocation:\s*false\b/.test(yamlContent)) {
          errors.push(`${rel(openaiYaml)}: expected allow_implicit_invocation: false`);
        }
      }
    } else if (hasOpenaiYaml) {
      errors.push(`${rel(openaiYaml)}: auto-discovered skill must omit agents/openai.yaml`);
    }
  }

  const reqMatch = content.match(/^## Requires\s*\n([\s\S]*?)(?=\n## |(?![\s\S]))/m);
  if (reqMatch) {
    for (const line of reqMatch[1].split('\n')) {
      const m = line.match(/^\s*-\s*`(ace-[a-z0-9-]+)`/);
      if (m && !validSkills.has(m[1])) {
        errors.push(`${rel(skillFile)}: Requires unknown skill "${m[1]}"`);
      }
    }
  }
}

// 2. Relative Markdown links in all skills/**/*.md
const mdFiles = walk(skillsDir).filter((f) => f.endsWith('.md'));
const linkRe = /(?<!!)\[[^\]]*\]\(([^)]+)\)/g;
const mdLinksByFile = new Map();

for (const file of mdFiles) {
  const content = stripCodeFences(fs.readFileSync(file, 'utf8'));
  const lines = content.split('\n');
  const resolvedMdLinks = [];
  lines.forEach((line, idx) => {
    let match;
    while ((match = linkRe.exec(line)) !== null) {
      const rawTarget = match[1].trim().split(/\s+/)[0];
      if (
        !rawTarget ||
        rawTarget.startsWith('http://') ||
        rawTarget.startsWith('https://') ||
        rawTarget.startsWith('#') ||
        rawTarget.startsWith('mailto:')
      ) {
        continue;
      }
      const targetPath = rawTarget.split('#')[0];
      if (!targetPath) continue;
      const resolved = path.resolve(path.dirname(file), targetPath);
      if (!fs.existsSync(resolved)) {
        errors.push(`${rel(file)}:${idx + 1}: broken link "${rawTarget}"`);
      } else {
        if (resolved.endsWith('.md') && resolved !== file) {
          resolvedMdLinks.push({ line: idx + 1, rawTarget, resolved });
        }
        // 5a. Max hop depth = 1 inside shared/
        const sharedRoot = path.join(skillsDir, 'ace', 'shared') + path.sep;
        if (
          file.startsWith(sharedRoot) &&
          resolved.startsWith(sharedRoot) &&
          resolved.endsWith('.md') &&
          resolved !== file
        ) {
          errors.push(
            `${rel(file)}:${idx + 1}: shared/ file links to another shared/ markdown file "${rawTarget}" (violates max hop depth = 1)`
          );
        }
      }
    }
  });
  mdLinksByFile.set(file, resolvedMdLinks);
}

// 5b. Every non-SKILL.md file directly linked from a skill's SKILL.md (excluding shared/ and templates/)
//     must not introduce 2-hop chains to other non-SKILL.md leaves unless that skill's SKILL.md also links them directly.
const sharedRoot = path.join(skillsDir, 'ace', 'shared') + path.sep;
for (const dirName of skillDirs) {
  const skillRoot = path.join(skillsDir, dirName);
  const entry = path.join(skillRoot, 'SKILL.md');
  if (!fs.existsSync(entry)) continue;
  const directFromEntry = new Set([entry, ...(mdLinksByFile.get(entry) ?? []).map((l) => l.resolved)]);

  const hop1Leaves = new Set();
  for (const resolved of directFromEntry) {
    if (resolved === entry) continue;
    if (resolved.startsWith(sharedRoot)) continue;
    if (path.basename(resolved) === 'SKILL.md') continue;
    if (resolved.includes(`${path.sep}templates${path.sep}`)) continue;
    hop1Leaves.add(resolved);
  }

  for (const file of hop1Leaves) {
    for (const { line, rawTarget, resolved } of mdLinksByFile.get(file) ?? []) {
      if (resolved.includes(`${path.sep}templates${path.sep}`)) continue;
      if (path.basename(resolved) === 'SKILL.md') continue;
      if (!directFromEntry.has(resolved)) {
        errors.push(
          `${rel(file)}:${line}: 2-hop link to "${rawTarget}" (not directly linked from ${rel(entry)})`
        );
      }
    }
  }
}

// 4. Skill references in skills/ace/SKILL.md and skills/ace/CONTINUE.md
for (const aceDoc of ['SKILL.md', 'CONTINUE.md']) {
  const aceFile = path.join(skillsDir, 'ace', aceDoc);
  if (fs.existsSync(aceFile)) {
    const aceContent = fs.readFileSync(aceFile, 'utf8');
    const skillRefRe = /`\/?(ace-[a-z0-9-]+)(?:\/[^`]+)?`/g;
    let match;
    while ((match = skillRefRe.exec(aceContent)) !== null) {
      if (!validSkills.has(match[1])) {
        errors.push(`${rel(aceFile)}: references unknown skill "${match[1]}"`);
      }
    }
  }
}

function countWords(text) {
  const trimmed = text.trim();
  return trimmed ? trimmed.split(/\s+/).length : 0;
}

function runGit(args) {
  return execFileSync('git', args, { cwd: repoRoot, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'] });
}

function reportWordDeltas(currentMdFiles) {
  try {
    runGit(['rev-parse', '--verify', 'HEAD']);
  } catch (err) {
    console.warn(`Note: skipped skill word-delta check (${err.message.split('\n')[0]}).`);
    return;
  }

  const rawStatus = runGit(['status', '--porcelain=v1', '-z', '--untracked-files=all', '--', 'skills']);
  if (!rawStatus) return;

  const touchedSkills = new Set();
  const entries = rawStatus.split('\0').filter(Boolean);
  for (let i = 0; i < entries.length; i += 1) {
    const status = entries[i].slice(0, 2);
    const filePath = entries[i].slice(3);
    const paths = [filePath];
    if (status.includes('R') || status.includes('C')) {
      i += 1;
      if (entries[i]) paths.push(entries[i]);
    }
    for (const p of paths) {
      if (!p.endsWith('.md')) continue;
      const parts = p.split('/');
      if (parts[0] === 'skills' && parts[1]) touchedSkills.add(parts[1]);
    }
  }

  if (touchedSkills.size === 0) return;

  const currentBySkill = new Map();
  for (const file of currentMdFiles) {
    const parts = rel(file).split(path.sep);
    if (parts[0] === 'skills' && parts[1]) {
      const list = currentBySkill.get(parts[1]) ?? [];
      list.push(file);
      currentBySkill.set(parts[1], list);
    }
  }

  console.log('Skill word-count deltas vs HEAD:');
  for (const skill of [...touchedSkills].sort()) {
    const headList = runGit(['ls-tree', '-r', '--name-only', '-z', 'HEAD', '--', `skills/${skill}`])
      .split('\0')
      .filter((p) => p.endsWith('.md'));

    let before = 0;
    for (const p of headList) {
      before += countWords(runGit(['show', `HEAD:${p}`]));
    }

    let after = 0;
    for (const file of currentBySkill.get(skill) ?? []) {
      after += countWords(fs.readFileSync(file, 'utf8'));
    }

    const delta = after - before;
    if (before === 0) {
      console.log(`  INFO: skills/${skill} new (${after} words)`);
    } else if (delta > 0) {
      console.warn(`  WARN: skills/${skill} grew by +${delta} words (${before} -> ${after})`);
    } else {
      console.log(`  OK:   skills/${skill} ${delta} words (${before} -> ${after})`);
    }
  }
}

reportWordDeltas(mdFiles);

// 8. Parity of GitHub Actions YAML blocks between templates/RUNNER_RECIPES.md and docs/RECIPES.md
{
  const templateRecipes = path.join(skillsDir, 'ace-setup', 'templates', 'RUNNER_RECIPES.md');
  const docsRecipes = path.join(repoRoot, 'docs', 'RECIPES.md');
  if (fs.existsSync(templateRecipes) && fs.existsSync(docsRecipes)) {
    const extractYaml = (file) =>
      [...fs.readFileSync(file, 'utf8').matchAll(/```yaml\n([\s\S]*?)```/g)].map((m) => m[1].trim());
    const tplBlocks = extractYaml(templateRecipes);
    const docBlocks = extractYaml(docsRecipes);
    if (tplBlocks.length !== docBlocks.length) {
      errors.push(
        `RUNNER_RECIPES.md (${tplBlocks.length} yaml blocks) and docs/RECIPES.md (${docBlocks.length} yaml blocks) differ in workflow count`
      );
    } else {
      for (let i = 0; i < tplBlocks.length; i += 1) {
        if (tplBlocks[i] !== docBlocks[i]) {
          errors.push(`YAML workflow block #${i + 1} drifted between ${rel(templateRecipes)} and ${rel(docsRecipes)}`);
        }
      }
    }
  }
}

if (errors.length > 0) {
  console.error(`lint-skills failed with ${errors.length} error(s):`);
  for (const err of errors) {
    console.error(`  - ${err}`);
  }
  process.exit(1);
}

console.log(`lint-skills passed (${skillDirs.length} skills, ${mdFiles.length} markdown files checked).`);
