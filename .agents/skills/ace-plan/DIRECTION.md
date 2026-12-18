# Direction

The Which level of `ace-plan`: help the user pick the one direction to take the project, or one part of it, next. Done means the user picked one direction or chose none, the directions they did not pick are parked, and the user said whether to plan the pick now.

## Scope

The whole project, or the feature, page, service, or area the message names, such as `checkout`. With no scope named, it is the whole project.

## Constraints

- Read only, except `ace/PRODUCT.md` and the tickets step 5 opens.
- Settle the anchor before offering directions, and rank every direction against it.
- Let the user pick; after the pick, go straight to step 5 and offer no further directions.

## Workflow

### 1. Anchor

The anchor is what makes one direction better than another. Read `ace/PRODUCT.md`, then ask one round of four questions, each with your recommended answer:

1. **Who** the scope is for.
2. **Goal**: the one outcome "better" means now, such as more people signing up, people coming back, faster work for them, fewer support requests, or a codebase that is cheaper to build on.
3. **Appetite**: how much work the next direction may take, such as a small change (S), one feature (M), or a multi-ticket bet (L/XL).
4. **Off-limits**: what the direction must leave alone, such as a part of the product, a dependency, or a kind of user.

Take each recommendation from `ace/PRODUCT.md` when it has the answer, otherwise from the README, the code, and the tickets. When the file answers all of Who, Goal, and Off-limits, ask a single question instead: still true, or what changed? Add the appetite to that question.

Wait for the answers. When the user names several goals, ask which one wins when they conflict.

### 2. Gather facts

When the harness can start sub-agents, start one for this step before you send the step 1 questions, so it runs while the user answers. Have it hand back facts only, without ideas. Otherwise do it yourself after step 1. Collect, for the scope:

- What it does today, from the README, the code, and the docs.
- Open tickets, searched as `ace/TICKET_TRACKER.md` says, including audit findings.
- What changed lately, from the git log.
- Any usage numbers, user feedback, or support notes the repo holds.

### 3. Offer directions

Write three to five directions. A direction is one bet on the goal and can hold several features. Keep only the ones that move the goal, fit the appetite, and stay clear of the off-limits list. Make them differ in kind: three versions of one idea count as one direction.

For each direction write:

- **Name**: a few words.
- **What**: what changes for the people in the scope, in one or two short sentences, or up to three short bullets when it covers several parts.
- **Why**: how it moves the goal, with the fact from step 2 behind it.
- **Size**: `S`, `M`, `L`, or `XL`, as [OPEN_TICKET.md](../ace-to-ticket/OPEN_TICKET.md) defines them.
- **Rules out**: what picking it means the project leaves undone for now.

Then ask one question: which direction? List each name and `none` as choices. Recommend one and say why in one sentence. In the same question, say what happens next: the directions not picked are parked as step 5 says, unless the user names ones to drop, and the anchor and the pick go into `ace/PRODUCT.md`.

The user's answer is the go-ahead for steps 5 and 6. Wait for it.

### 4. Pick

Offer at most two direction sets, plus one final set if the user corrects the anchor:

- **One direction**: that is the pick.
- **Changed or combined**: rewrite it with all five fields and confirm.
- **None, wants others**: after round 1, ask what missed and offer one new set. After round 2, ask which part of the anchor is wrong; if corrected, offer one final set, else stop with nothing picked.
- **None, done**: stop with nothing picked. Park and record nothing unless asked.

### 5. Park the rest

For each direction the user neither picked nor dropped, search the tickets for one that already holds it, as `ace/TICKET_TRACKER.md` says, and skip it when one does. Open a ticket for each of the rest with [OPEN_TICKET.md](../ace-to-ticket/OPEN_TICKET.md):

- Title: the direction's name.
- Type: `Feature`, or `Chore` when nobody using the product would notice the change.
- Size as step 3 rated it. Risk as that file defines it.
- Who this is from: Plan.
- Goal: the direction's What. Task: its Why, its Rules out, and one line that says it was parked when the user picked another direction, and is planned with `ace-plan` before anyone builds it.
- Done when: `- [ ] A person picked this direction, and its plan is settled in tickets.`

Leave each ticket in needs-human, whatever `autonomy.ready_approved_tickets` says. Nobody has planned it.

With no ticket tracker, write one line per parked direction in the reply instead: its name, What, and Size.

### 6. Record

Write the anchor and the pick into `ace/PRODUCT.md` (sections: `Users`, `Goal`, `Non-goals`, and `Directions` with one line per scope). When the file is missing, create it from [the template](../ace-setup/templates/PRODUCT.md). Otherwise change only the sections whose answer changed. In Directions, the scope gets one line, `- <scope>: <name>. <What> (picked <date>)`, which replaces that scope's earlier line. The appetite stays out of the file: it belongs to one run.

### 7. Plan now, or stop

Summarize the pick (`name` and `What`), anchor (`goal`, `who`, `appetite`), parked ticket URLs (omit if none), and `ace/PRODUCT.md` status (`created`, `updated`, or `unchanged`). Then ask whether to plan the pick now or stop (recommend planning now unless the user said it should wait).

Now: go on with How in `ace-plan`, with the pick as the plan (premise settled). Stop: end and note that `Plan <name>` picks it up later.
