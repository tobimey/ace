# Mutants

Code no test guards: the mutation tool changes it, and every test still passes.

## Before scanning

Take the mutation command from "Deep checks" in `ace/VERIFY.md` (or the package verify file). Without one, stop and offer `/ace-setup testing`. Run it on the scope only, with the tool's file filter, and read the Tests section of the coding standards.

## Find

A surviving mutant in behavior a user or caller relies on: a flipped condition, a moved boundary, a removed call, or a changed return value.

## Drop

- Equivalent mutants, whose change keeps behavior the same.
- Mutants in logging, message text, and code with no caller.

## Fix

Add the smallest test at the public interface that fails on the mutant and passes on the real code. Break the code the way the mutant did to see it fail, then restore it. Change no production code. Cover one file's survivors per run.

## Report

Change: the tests added, and the scope's mutation score before and after.
