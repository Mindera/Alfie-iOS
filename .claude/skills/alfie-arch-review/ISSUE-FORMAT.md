# Issue format

The body of an `[Architecture Review]` issue.

GitHub renders Mermaid inside issue bodies and sanitises inline SVG, so Mermaid and tables carry every diagram. Jira renders no Mermaid: under `--jira` the diagrams degrade to code fences and the prose carries more.

The diagrams do the explaining. Prose is sparse and uses the `codebase-design` glossary without ceremony. Where a diagram needs a paragraph to be understood, redraw the diagram.

## Sections

### Header

One sentence: what is shallow, or what is broken. No preamble, no throat-clearing.

Then a badge line — strength and what it fixes:

    **Strong** · fixes a live defect on the purchase path

Then one sentence on why this candidate and not the runner-up, naming the runner-up. The next run reads it to see what keeps losing.

Where the work contradicts an ADR outright, raise it only when the friction is real enough to warrant reopening the ADR, and mark it here with a callout: _"contradicts ADR-0007, but worth reopening because…"_.

### Evidence

A table, every row opened first-hand.

| What happens | Where |
| --- | --- |
| Errors are classified | `Sources/Core/.../RetryInterceptor.swift:88` |
| Classification is collapsed to `.generic` | `Sources/Core/.../ProductService.swift:54` |
| Six branches map errors that can never arrive | `Sources/Model/.../ProductListingViewErrorType.swift:22-48` |

### Before / after

Two Mermaid blocks, before then after. Style the leaking edge red and the deep module dark, so the eye finds the problem before the reader finds the prose.

The after diagram shows the shape, not the signature: the issue reports evidence and leaves the interface to whoever picks the work up.

```mermaid
flowchart LR
  A[RetryInterceptor] -->|".rateLimited / .serverError"| B[ProductService]
  B -->|".generic"| C[ProductListingViewModel]
  C --> D[6 branches, unreachable]
  classDef leak stroke:#dc2626,stroke-width:2px
  class B,D leak
```

### The leak

Where information dies. A `sequenceDiagram` reads well when the point is "classified here, destroyed one hop later":

```mermaid
sequenceDiagram
  RetryInterceptor->>ProductService: .rateLimited
  Note right of ProductService: collapsed to .generic
  ProductService->>ViewModel: .generic
  Note right of ViewModel: 5 of 6 branches now dead
```

State the verdict plainly under the diagram: the defect is reachable, with the path traced, or it is unreachable and the issue is about the dead shape instead.

### Benefits

What the deepening buys, in glossary terms: **locality** — where bugs concentrate once the change lands; **leverage** — one interface against the call sites it governs; and the tests — which become writable that aren't today, and which break when the seam moves.

Name the gain in the glossary: *"locality: bugs concentrate in one module"*, *"leverage: one interface, 6 call sites"*. Counts, not adjectives.

### Provenance

    Fingerprint: error-seam@Sources/Core/Services/API/Product
    HEAD: 5d270fd · 21 Sep 2026 · week 1

Where an earlier pick was disproved, add one line: `originally picked <X>; research disproved it because <Y>`.

Where the fingerprint matched a closed issue, add one line naming it and the commit that closed it, so the regression is on the record.

Where the shape drifted rather than being chosen, add one line naming the commit that introduced it.

## Tone

Plain English, concise, glossary terms exact.

Two vocabularies: `GLOSSARY.md` names the domain, `codebase-design` names the architecture. If `GLOSSARY.md` defines "Order," write "the Order intake module," not "the FooBarHandler," and not "the Order service."

**Use**: module, interface, implementation, depth, deep, shallow, seam, adapter, leverage, locality.

**Never substitute**, on top of the drift the vocabulary skill already names: unit, layer, wrapper (for module) · signature (for interface).
