# Naming

A name fails when a reader cannot tell from it why the thing exists and what it does.

## Before scanning

Read the glossary in the root agents file, and `ace/GLOSSARY.md` when it exists. Its terms are the product's words.

## Find

Read what a reader sees without opening a body: file names, exports, and local functions that are the only map of their file. Guess what each does from its name, then read the body. A wrong guess is a finding:

- **Opaque or vague:** hides purpose or uses a generic verb (`process`, `handle`, `run`) with no clear object, or lists mechanics (`fetchThenSave`, `stripeWrapper`, `memberArray`) instead of the domain concept or outcome.
- **Misleading or off-glossary:** promises more than the body does (`syncAllContacts` setting one field), uses a synonym where the glossary has a term, or uses another word than nearby code for the same thing.
- **Unnameable:** no few honest words fit because the unit mixes several jobs.

## Drop

- What a linter or the coding standards own: case, prefixes, suffixes, file-name punctuation.
- An honest name you would only rephrase.
- A name that code outside the repository depends on.

## Fix

Rename one cluster: one concept, or the names that must change together to stay aligned. Rename a file and its main symbol together. Report as candidates an Unnameable unit, with the jobs it mixes, and a name that needs a word the glossary lacks.
