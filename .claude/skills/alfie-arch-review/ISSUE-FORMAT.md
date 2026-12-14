# Issue format

The body of an `[Architecture Review]` issue.

The visuals do the explaining. Prose is sparse. For each point pick the smallest view that makes it clear, place it next to the short text it supports, and keep only the calls, files, states and seams the point needs. Where a visual needs a paragraph to be understood, redraw it.

GitHub renders Mermaid and colours `diff` fences. Jira renders no Mermaid: under `--jira` a Mermaid block becomes a call tree or pseudocode.

Two vocabularies, both exact: `GLOSSARY.md` names the domain, `codebase-design` names the architecture. Where `GLOSSARY.md` defines "Cart", write "the Cart module", not "the BasketHandler" or "the Cart service". Write module where unit, layer or wrapper comes to mind, and interface where signature does.

## Sections

### Header

One sentence: what is shallow, or what is broken.

Then a badge line, strength and what it fixes:

    **Strong** · fixes a live defect on the purchase path

Then the one-sentence why from step 2, naming the runner-up.

Where the work contradicts an ADR, raise it only when the friction warrants reopening the ADR, and mark it with a callout: _"contradicts ADR-0007, but worth reopening because…"_.

### Evidence

A table, every row opened first-hand.

| What happens | Where |
| --- | --- |
| Errors are classified | `Sources/Core/.../RetryInterceptor.swift:88` |
| Classification is collapsed to `.generic` | `Sources/Core/.../ProductService.swift:54` |
| Six branches map errors that can never arrive | `Sources/Model/.../ProductListingViewErrorType.swift:22-48` |

### Before / after

One `diff` block: the surrounding shape stays, the red lines are the leak, the green lines the deepening. A `#` comment names what each changed line does. Show the shape and leave the interface to whoever picks the work up.

Match the diff shape to the deepening. A call tree, when the path changes:

```diff
 loadProducts
   ProductService.fetch
     RetryInterceptor               # classifies .rateLimited / .serverError
-    catch → .generic               # the classification dies here
+    rethrow the classified error
   ProductListingViewModel
-    6 branches, 5 unreachable
+    one branch per error that arrives
```

A file tree, when modules merge, move or go:

```diff
 Sources/Core/Services/API/Product/
 ├── ProductService.swift           # owns the error mapping
-├── ProductErrorMapper.swift       # pass-through, 1 caller
 └── RetryInterceptor.swift
```

Pseudocode, when state or control flow changes:

```diff
 on(fetch fails)
-  show the generic error
+  if rate limited
+    retry after the delay
+  show the error that arrived
```

### The leak

Where information dies, traced on the real path. Pick the view that fits.

A call tree, for one path through the code:

```text
loadProducts
  ProductService.fetch                    ProductService.swift:54
    RetryInterceptor → .rateLimited       RetryInterceptor.swift:88
    catch → .generic                      # classification lost
  ProductListingViewModel.handle(.generic)
    5 of 6 branches unreachable           ProductListingViewErrorType.swift:22-48
```

A Mermaid `sequenceDiagram`, when several modules pass the data along:

```mermaid
sequenceDiagram
  RetryInterceptor->>ProductService: .rateLimited
  Note right of ProductService: collapsed to .generic
  ProductService->>ViewModel: .generic
  Note right of ViewModel: 5 of 6 branches now dead
```

Pseudocode, when the leak is in the logic of one place:

```text
on(error)
  classify it            # .rateLimited, .serverError, …
  map every case to .generic
  return .generic        # the caller can no longer tell them apart
```

Under the visual, the verdict: the defect is reachable, with the path traced, or it is unreachable and the issue is about the dead shape.

### Benefits

What the deepening buys, in counts:

- **locality**: where bugs concentrate once the change lands, e.g. _"bugs concentrate in one module"_
- **leverage**: one interface against the call sites it governs, e.g. _"one interface, 6 call sites"_
- **tests**: which become writable, and which break when the seam moves

### Provenance

    Fingerprint: error-seam@Alfie/AlfieKit/Sources/Core/Services/API/Product
    HEAD: 5d270fd · 21 Sep 2026 · week 1

Add one line for each that applies:

- An earlier pick was disproved: `originally picked <X>; research disproved it because <Y>`.
- The fingerprint matched a fixed issue: the issue and the commit that closed it.
- The shape drifted: the commit that introduced it.
