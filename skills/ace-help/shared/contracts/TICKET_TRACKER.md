# `ace/TICKET_TRACKER.md`

Defines the sections a ticket tracker provides and how ticket states work.

| Section | What it holds |
| --- | --- |
| Ticket references | How a ticket is written in a commit, branch, or pull request body (`#123`, `ENG-123`) |
| Read a ticket | How to read a ticket with its comments |
| Search tickets | How to search tickets by text |
| Open a ticket | How to open a ticket with title, body, type, and Risk marked `ace-created` (in `needs-human` by default, or directly in `ready` when opening an unblocked, person-approved ticket with `autonomy.ready_approved_tickets: true`), plus Size when recorded. Every label Ace adds starts with `ace` |
| Update a ticket | How to change a ticket's title, body, type, Risk, and optional Size |
| Sub-tickets and blocking | How to attach a sub-ticket to a parent and mark a blocker |
| Ticket states | How the tracker shows `needs-human`, `ready`, and `working` |
| Find ready tickets | How to list open `ready` tickets with no open blockers, in work order |
| Find working tickets | How to list open `working` tickets (to release claims from dead runs) |
| Set a ticket state | How to move a ticket between states and read its state back |
| Comment on a ticket | How to post a comment on a ticket and how to close one |

**Built-in GitHub Issues.** When `ticket_tracker` in `ace/config.json` is `github-issues`, Ace uses `GITHUB_ISSUES.md` for every section above unless `ace/TICKET_TRACKER.md` overrides that section. Without that key, `ace/TICKET_TRACKER.md` is the whole tracker.

**Default (no tracker).** Skip every ticket step except "Open a ticket", which writes title, type, Size, Risk, and body into the reply and offers `ace-setup tickets`. (Also on GitHub, because opening an issue by mistake can be public.)

## Ticket states

- **needs-human**: a person must look at the ticket. Agent-opened tickets start here by default (except unblocked tickets from a person-approved plan when `autonomy.ready_approved_tickets` is `true`, which may open directly in `ready`), and `ace-work-ticket` moves a ticket here when it stops for a person.
- **ready**: an agent may work the ticket. Set by a person, or by `ace-to-ticket` when `autonomy.ready_approved_tickets` is `true` for a plan a person approved.
- **working**: `ace-work-ticket`, or `ace-implement` or `ace-fix` on a ready ticket, claimed it until a pull request merges and closes it. Past the 90-minute grace window (which protects an overlapping run), the next `ace-work-ticket` run moves it back to `needs-human` with a comment when its pull request closed, or when `ace-work-ticket` claimed it and opened none.

Tickets outside these states are outside the agent queue. The `ace-created` mark stays for good.
