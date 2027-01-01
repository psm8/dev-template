`openspec-matt lint` checks the sections, their order, the links and the map. Leave out the two optional sections when they are empty. A part too full for one box gets its own map: a `mermaid` block under its heading, whose boxes open `####` headings below it.

````md
# <System>

<One or two sentences: what it is for, and what it consists of.>

## What it does

- <capability>: [<spec>](specs/<spec>.md)

## What it promises

| Promise | Decided in | Checked by |
|---|---|---|
| <a number or a rule others rely on> | [<ADR or spec>](...) | <test, metric, or "unproven"> |

Core entities: <names>, see the [glossary](../GLOSSARY.md).

## Map

```mermaid
flowchart TB
  user(["<who uses it>"]):::outside
  a["<b>Part</b><br>what it does"]
  b["<b>Other part</b><br>what it does"]
  user --> a
  a -->|"what is sent"| b
  a -.->|"event: what happened"| b
  click a "<full web address of this page>#part"
  click b "<full web address of this page>#other-part"
  classDef outside stroke-dasharray: 4 4
```

Not built yet: <links and promised numbers, or remove this line>

## Decisions by part

### Part

- [<words from the ADR or spec>](adr/<file>.md): <why it matters for this part>

### Other part

- None written down.

## Next shape

<Optional, after a reshape session: links to its ADRs and the steps in order. Remove when built.>

## Decisions without a home

- <Optional. A choice>: <the owner's reason, or "no strong reason">
````

- About nine boxes a map.
- `:::outside` marks people and services the page decides nothing about. They need no `click`.
- Write "event" in the label of an event arrow: GitHub sometimes draws dotted arrows solid.
