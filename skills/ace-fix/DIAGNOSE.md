# Diagnose

Find and prove the root cause of an unclear or intermittent bug before fixing it. Done means one command goes red, the repro is minimal, one hypothesis is confirmed by a probe, all temporary files and logs are removed, and the cause and regression-test seam are clear.

## Constraints

- Build the loop first; form root-cause theories only after a loop command goes red.
- Change the repository only for loop files and tagged debug lines. Step 5 removes them.
- Change one variable per probe.
- Find facts yourself. Ask the user only for access, a captured artifact, or a decision.
- Redact every secret in commands, output, and artifacts you show: write `<REDACTED>` in its place. Pass credentials through environment variables.
- Take the test command from the "Checks" section of `ace/VERIFY.md`, how to start the app from "Run the app", and how to try a behavior from "Check behavior". When one is missing, build the loop without it and name the gap in the report.
- Slowness with correct results belongs to `ace-fix`'s slowness path, not here.

## Workflow

1. **Build a loop that goes red.** Spend most of the effort here. Pick the fastest seam that reaches the bug:
   - **Direct:** a failing test, CLI call with fixture diff, HTTP request script, or browser run (using the tool [ace-verify/DEFAULTS.md](../ace-verify/DEFAULTS.md) picks, checking DOM, console, or network).
   - **Isolated or captured:** replay a captured request, payload, or event log, or run a throwaway harness over the smallest code path.
   - **Intermittent or regression:** fuzz random inputs, amplify concurrency/load/timing, run a differential old-vs-new check, or use `git bisect run` between known good and bad states.
   - **Last resort (HITL):** read [scripts/hitl-loop.template.sh](scripts/hitl-loop.template.sh), copy it outside the repository, fill in the steps, and ask the user to run it and paste the Captured block back.

   Tighten the loop: make it fast, assert on the exact symptom, and pin varying inputs (time, seeds, network, filesystem). Ready once it goes red reliably on the exact symptom in seconds. If no loop goes red, stop, report what you tried, and ask for access, an artifact (log, HAR, recording), or temporary logging.

2. **Shrink the repro.** Cut inputs, callers, config, data, and steps one at a time, rerunning after each cut until removing anything else makes the loop pass.

3. **Rank hypotheses.** Write 3 to 5 falsifiable hypotheses, most likely first ("If X is the cause, changing Y makes the bug go away"). Show the list and continue without waiting.

4. **Probe.** Test hypotheses in order, one prediction per probe, using a debugger/REPL or logs tagged with a unique prefix (such as `[DEBUG-a4f2]`). Done when one prediction holds and the rest are ruled out. If all fail, write new hypotheses once; if two rounds confirm nothing, clean up and report what was ruled out and what fact or access is missing. Identify the regression-test seam (public interface that replays the bug at the real call site, or note "no seam" and why).

5. **Clean up.** Remove every tagged debug line and throwaway file, keeping only a failing test at the confirmed seam.

6. **Report.** State concisely: the observed symptom, the red loop command and redacted output, the minimal repro, the confirmed cause with evidence and `path:line`, the kept failing regression test and seam (or "no seam" and why), plus any ruled-out hypotheses or missing `ace/VERIFY.md` gaps (omit empty items).
