# Agent Instructions

- this file explains development, testing, documentation and QA conventions

- we use MUST, SHOULD, MAY, etc. as in RFC 2119

## Context

- agents SHOULD read the index of the relevant docs/ directory
  (design, maintainer, operator) before starting a task

- for topics this file does not cover, follow the existing code and
  ask the maintainers instead of inventing a convention

## Writing Style

- documentation and comments MUST be written in simple technical English

- when changing documentation (including this file), prefer refining
  existing text to adding new text

- when writing new text, wrap lines longer than ~80 characters

- a `<!-- keep in sync with ... -->` comment marks text copied
  elsewhere: agents MUST update the other side when changing it

## README

- the toplevel README.md is a landing page: it says what the package
  is and links to the docs directories

- it MUST NOT hold design or procedures, except for a quick start
  that MAY repeat the commands in docs/operator/installing.md

- agents MUST update it when adding, removing, or renaming a docs/
  subdirectory

## Design Documents

- the [docs/design](docs/design) directory contains living design documents

- they SHOULD explain the design (what and why) in its simplest form,
  not mirror the code: the code MAY refine it (e.g., optimizations,
  robustness) without changing its contract, and code comments
  document such refinements

- agents MUST curate design documents when authoring changes

- agents MUST check whether human changes require design document changes

- agents MUST edit design documents in place so that they describe the current
  design, instead of appending dated updates or notes about what changed

- agents MUST keep the docs/design/README.md index in sync when adding,
  removing, or renaming a design document

## Maintainer Documentation

- the docs/maintainer directory explains how to perform maintenance
  tasks (build, bump a component, release, test deploy)

- it MUST be written as short bullet points in simple technical
  English, one task per section

- it SHOULD link to docs/design for the why, instead of repeating it

- it MAY restate a design fact as an instruction or consequence, but
  MUST NOT repeat its reasons: those live in docs/design

- agents MUST update it when a change alters a maintenance procedure

- agents MUST keep the docs/maintainer/README.md index in sync when
  adding, removing, or renaming a file

## Operator Documentation

- the docs/operator directory explains how to install, configure,
  upgrade, and operate a node

- the Maintainer Documentation rules apply to it, with these exceptions:

  - its readers are outside M-Lab, so it MUST NOT describe M-Lab
    internals (test VMs, Cloud Build, staging and sandbox, CI)

  - registration, eligibility, and hardware and network requirements
    live in the [BYOS overview](https://www.measurementlab.net/kb/byos-overview/)
    (source: `src/content/kb/byos-overview.md` in m-lab/measurementlab.net):
    it MUST link to that page instead of repeating them, except for
    requirements an operator needs while installing or configuring
    (e.g., the OS, the uplink minimum), which it MAY copy with a
    `keep in sync` comment

  - it MAY assume that readers know apt, systemctl, and journalctl

## Comments

- design rationale belongs in docs/design and procedures belong in
  docs/maintainer or docs/operator; code comments explain
  implementation choices and local, tricky details, and link to
  those documents instead of repeating them

- text shown to operators on the node (config file templates,
  debconf templates, messages, the mlab-node(7) manual page) is
  interface, not comments: it MAY repeat docs/operator, and agents
  MUST keep the two consistent

- when trimming comments in a file, add one reference at the top,
  e.g. `See docs/design/packaging.md.`; in files installed on the
  node, also name the repository, e.g. `See docs/design/packaging.md
  in https://github.com/m-lab/byos-debian.`

- trimming MUST NOT lose facts: when a fact is not in docs/design,
  docs/maintainer, or docs/operator, do not move it; list it for
  the maintainers, with a suggested place

- agents MUST NOT change comments that contradict the design documents;
  they MUST report them to the maintainers (a comment explaining how the
  code refines the design is not a contradiction)

## Commits and Pull Requests

- commit messages and PR descriptions MUST be written in simple
  technical English, and SHOULD be short

- they SHOULD motivate the change, so that a reviewer knows why
  the code has been changed

- a change to the built package MUST update `debian/changelog`, as
  explained in [docs/maintainer/releasing.md](docs/maintainer/releasing.md)
