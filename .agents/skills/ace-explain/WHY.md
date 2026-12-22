# Why

Find out why the code is the way it is, from the record, not from the code. The code shows what was built. The record shows what the authors meant. Done means the user knows the reasons that were written down, which parts are your inference, and what nobody wrote down.

## Constraints

- Cite each reason: commit hash, pull request, ticket, or doc, and quote the author where you can.
- Mark every inference of your own as an inference. Present only what the record says as a stated reason.
- "The record does not say" is a valid answer. Say it instead of filling the gap.

## Steps

1. Find the commit that introduced the code and each later commit that changed its behavior.
2. Read the discussion behind each commit that matters:
   - Pull requests: follow [GITHUB_PR.md](../ace-help/shared/github/GITHUB_PR.md), including its "Linked tickets" section.
   - Tickets: follow the "Read a ticket" and "Search tickets" sections of `ace/TICKET_TRACKER.md`.
   - ADRs in `ace/adrs/`. An ADR that covers the code is the strongest stated reason.
   - Other docs the repo keeps, such as specs and the glossary.
3. If the trail is thin, look wider: code comments, tests named after a bug, the changelog.
4. If the user asks whether the reason still holds, check the reason against the code and its callers now.

**Output:** the answer first. Then the evidence, oldest first, with citations. Then your inferences, marked as such. Then what the record does not answer.
