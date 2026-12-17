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
//   9. Synced shared blocks (<!-- sync:<id> --> ... <!-- /sync:<id> -->) match their canonical files under
//      skills/ace/shared/ with rebased relative links, and no skill links to inline-only synced sources.
//
// Usage:
//   node scripts/lint-skills.mjs [--sync] [--repo-root <dir>]

import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

function parseArgs(argv) {
  let sync = false;
  let repoRoot = process.cwd();
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--sync') {
      sync = true;
    } else if (arg === '--repo-root') {
      const value = argv[i + 1];
      if (!value) {
        console.error('Missing value for --repo-root');
        process.exit(2);
      }
      repoRoot = path.resolve(value);
      i += 1;
    } else {
      console.error(`Unknown argument: ${arg}`);
      process.exit(2);
    }
  }
  return { sync, repoRoot };
}

const { sync: syncMode, repoRoot } = parseArgs(process.argv.slice(2));
const skillsDir = path.join(repoRoot, 'skills');
const errors = [];

const SYNC_SOURCES = {
  conventions: {
    source: 'skills/ace/shared/CONVENTIONS.md',
    forbidLinks: true,
    targets: [
      'skills/ace/SKILL.md',
      'skills/ace-audit/SKILL.md',
      'skills/ace-babysit-pr/SKILL.md',
      'skills/ace-explain/SKILL.md',
      'skills/ace-fix/SKILL.md',
      'skills/ace-garden/SKILL.md',
      'skills/ace-implement/SKILL.md',
      'skills/ace-plan/SKILL.md',
      'skills/ace-review/SKILL.md',
      'skills/ace-work-ticket/SKILL.md',
    ],
  },
  questions: {
    source: 'skills/ace/shared/QUESTIONS.md',
    forbidLinks: true,
    targets: [
      'skills/ace-babysit-pr/SKILL.md',
      'skills/ace-fix/SKILL.md',
      'skills/ace-implement/SKILL.md',
      'skills/ace-optimize-factory/SKILL.md',
      'skills/ace-plan/SKILL.md',
      'skills/ace-setup/SKILL.md',
      'skills/ace-work-ticket/SKILL.md',
    ],
  },
  'review-fixes': {
    source: 'skills/ace/shared/REVIEW_FIXES.md',
    forbidLinks: false,
    targets: [
      'skills/ace-babysit-pr/SKILL.md',
      'skills/ace-review/SKILL.md',
    ],
  },
};

function toPosix(p) {
  return p.split(path.sep).join('/');
}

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
  return toPosix(path.relative(repoRoot, p));
}

function stripCodeFences(content) {
  return content.replace(/```[\s\S]*?```/g, (match) =>
    match.replace(/[^\n]/g, ' ')
  );
}

function rebaseRelativeLinks(content, sourceFile, destFile) {
  const sourceDir = path.dirname(sourceFile);
  const destDir = path.dirname(destFile);
  const fenceRe = /```[\s\S]*?```/g;
  const parts = [];
  let lastIndex = 0;
  let fenceMatch;

  const rewriteSegment = (segment) =>
    segment.replace(/(?<!!)(\[[^\]]*\]\()([^)]+)(\))/g, (full, prefix, rawInside, suffix) => {
      const trimmed = rawInside.trim();
      const spaceIdx = trimmed.search(/\s/);
      const rawTarget = spaceIdx === -1 ? trimmed : trimmed.slice(0, spaceIdx);
      const rest = spaceIdx === -1 ? '' : trimmed.slice(spaceIdx);
      if (
        !rawTarget ||
        rawTarget.startsWith('http://') ||
        rawTarget.startsWith('https://') ||
        rawTarget.startsWith('#') ||
        rawTarget.startsWith('mailto:')
      ) {
        return full;
      }
      const hashIdx = rawTarget.indexOf('#');
      const targetPath = hashIdx === -1 ? rawTarget : rawTarget.slice(0, hashIdx);
      const hash = hashIdx === -1 ? '' : rawTarget.slice(hashIdx);
      if (!targetPath) return full;
      const absTarget = path.resolve(sourceDir, targetPath);
      const rebased = toPosix(path.relative(destDir, absTarget));
      return `${prefix}${rebased}${hash}${rest}${suffix}`;
    });

  while ((fenceMatch = fenceRe.exec(content)) !== null) {
    parts.push(rewriteSegment(content.slice(lastIndex, fenceMatch.index)));
    parts.push(fenceMatch[0]);
    lastIndex = fenceMatch.index + fenceMatch[0].length;
  }
  parts.push(rewriteSegment(content.slice(lastIndex)));
  return parts.join('');
}

function renderSyncedBlock(id, sourceFile, destFile) {
  const raw = fs.readFileSync(sourceFile, 'utf8').trim();
  if (!raw.startsWith('# ')) {
    throw new Error(`${rel(sourceFile)} must start with a level-1 heading ("# ") to be synced`);
  }
  const demoted = `#${raw}`;
  const rebased = rebaseRelativeLinks(demoted, sourceFile, destFile);
  return `<!-- sync:${id} -->\n\n${rebased}\n\n<!-- /sync:${id} -->`;
}

function findSyncBlocks(content) {
  const masked = stripCodeFences(content);
  const lines = content.split('\n');
  const maskedLines = masked.split('\n');
  const openRe = /^<!--\s*sync:([a-z0-9-]+)\s*-->$/;
  const closeRe = /^<!--\s*\/sync:([a-z0-9-]+)\s*-->$/;

  const blocks = [];
  const parseErrors = [];
  let current = null;

  for (let i = 0; i < lines.length; i += 1) {
    const trimmed = maskedLines[i].trim();
    const openMatch = trimmed.match(openRe);
    if (openMatch) {
      if (current) {
        parseErrors.push(`line ${i + 1}: nested sync marker "<!-- sync:${openMatch[1]} -->" inside "${current.id}"`);
        continue;
      }
      current = { id: openMatch[1], startLine: i };
      continue;
    }
    const closeMatch = trimmed.match(closeRe);
    if (closeMatch) {
      if (!current) {
        parseErrors.push(`line ${i + 1}: unexpected closing sync marker "<!-- /sync:${closeMatch[1]} -->"`);
        continue;
      }
      if (current.id !== closeMatch[1]) {
        parseErrors.push(
          `line ${i + 1}: mismatched closing sync marker "<!-- /sync:${closeMatch[1]} -->" for "${current.id}"`
        );
        current = null;
        continue;
      }
      blocks.push({
        id: current.id,
        startLine: current.startLine,
        endLine: i,
        text: lines.slice(current.startLine, i + 1).join('\n'),
      });
      current = null;
    }
  }

  if (current) {
    parseErrors.push(`line ${current.startLine + 1}: unclosed sync marker "<!-- sync:${current.id} -->"`);
  }

  return { blocks, parseErrors };
}

function processSyncedBlocks(mdFiles, writeChanges) {
  const expectedByTarget = new Map();
  const forbiddenSources = new Map();

  for (const [id, spec] of Object.entries(SYNC_SOURCES)) {
    const sourceAbs = path.join(repoRoot, spec.source);
    if (!fs.existsSync(sourceAbs)) {
      errors.push(`sync:${id}: canonical source "${spec.source}" does not exist`);
      continue;
    }
    if (spec.forbidLinks) {
      forbiddenSources.set(sourceAbs, id);
    }
    for (const targetRel of spec.targets) {
      const targetAbs = path.join(repoRoot, targetRel);
      if (!fs.existsSync(targetAbs)) {
        errors.push(`sync:${id}: declared target "${targetRel}" does not exist`);
        continue;
      }
      const list = expectedByTarget.get(targetAbs) ?? new Set();
      list.add(id);
      expectedByTarget.set(targetAbs, list);
    }
  }

  let updatedFiles = 0;

  for (const file of mdFiles) {
    const original = fs.readFileSync(file, 'utf8');
    const { blocks, parseErrors } = findSyncBlocks(original);
    for (const err of parseErrors) {
      errors.push(`${rel(file)}: ${err}`);
    }

    const expectedIds = expectedByTarget.get(file) ?? new Set();
    const seenIds = new Set();
    const replacements = [];

    for (const block of blocks) {
      const spec = SYNC_SOURCES[block.id];
      if (!spec) {
        errors.push(`${rel(file)}:${block.startLine + 1}: unknown sync block "${block.id}"`);
        continue;
      }
      if (seenIds.has(block.id)) {
        errors.push(`${rel(file)}:${block.startLine + 1}: duplicate sync block "${block.id}"`);
        continue;
      }
      seenIds.add(block.id);

      if (!expectedIds.has(block.id)) {
        errors.push(`${rel(file)}:${block.startLine + 1}: undeclared sync block "${block.id}" (not in SYNC_SOURCES.${block.id}.targets)`);
        continue;
      }

      const sourceAbs = path.join(repoRoot, spec.source);
      if (!fs.existsSync(sourceAbs)) continue;

      let expectedText;
      try {
        expectedText = renderSyncedBlock(block.id, sourceAbs, file);
      } catch (err) {
        errors.push(err.message);
        continue;
      }

      if (block.text !== expectedText) {
        if (writeChanges) {
          replacements.push({ startLine: block.startLine, endLine: block.endLine, text: expectedText });
        } else {
          errors.push(
            `${rel(file)}:${block.startLine + 1}: synced block "${block.id}" drifted from ${spec.source} (run "node scripts/lint-skills.mjs --sync")`
          );
        }
      }
    }

    for (const id of expectedIds) {
      if (!seenIds.has(id)) {
        errors.push(`${rel(file)}: missing expected sync block "<!-- sync:${id} -->"`);
      }
    }

    if (writeChanges && replacements.length > 0 && parseErrors.length === 0) {
      const lines = original.split('\n');
      for (const rep of replacements.sort((a, b) => b.startLine - a.startLine)) {
        lines.splice(rep.startLine, rep.endLine - rep.startLine + 1, ...rep.text.split('\n'));
      }
      fs.writeFileSync(file, lines.join('\n'), 'utf8');
      updatedFiles += 1;
    }
  }

  return { forbiddenSources, updatedFiles };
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

// 9. Synced shared blocks (run before link validation so --sync writes rebased links first)
const mdFiles = walk(skillsDir).filter((f) => f.endsWith('.md'));
const { forbiddenSources, updatedFiles } = processSyncedBlocks(mdFiles, syncMode);

// 2. Relative Markdown links in all skills/**/*.md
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
        if (forbiddenSources.has(resolved)) {
          const syncId = forbiddenSources.get(resolved);
          errors.push(
            `${rel(file)}:${idx + 1}: links to inline-synced source "${rawTarget}" (use <!-- sync:${syncId} --> instead)`
          );
        }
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
    const parts = rel(file).split('/');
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

if (syncMode && updatedFiles > 0) {
  console.log(`Synced shared blocks in ${updatedFiles} file(s).`);
}
console.log(`lint-skills passed (${skillDirs.length} skills, ${mdFiles.length} markdown files checked).`);
