# Agent Instructions

- explains development, testing, documentation and QA conventions

- we use MUST, SHOULD, MAY, etc. as in RFC 2119

## WIP Warning

- this document is a work in progress: it only specifies what is written
  below; topics it does not cover have no convention yet

- for topics not covered here, follow the existing code and ask
  the maintainers instead of inventing a convention

- specifically, the toplevel README.md file is out of scope
  for now and MUST NOT be changed

## Writing Style

- documentation and comments MUST be written in simple technical English

- when writing new text, wrap lines longer than ~80 characters

## Design Documents

- the [docs/design](docs/design) directory contains living design documents

- they SHOULD explain the design (what and why), not mirror the code

- agents MUST curate design documents when authoring changes

- agents MUST check whether human changes require design document changes

- agents MUST edit design documents in place so that they describe the current
  system, instead of appending dated updates or notes about what changed

## Comments

- design rationale belongs in docs/design; code comments explain
  implementation choices and local, tricky details

- when trimming comments in a file, add one reference at the top,
  e.g. `See docs/design/packaging.md.`; in files installed on the
  node, also name the repository, e.g. `See docs/design/packaging.md
  in https://github.com/m-lab/byos-debian.`

- trimming MUST NOT lose facts: when a fact is not in the design
  documents, do not move it; list it for the maintainers, with a
  suggested place

- agents MUST NOT change comments that contradict the design documents;
  they MUST report them to the maintainers
