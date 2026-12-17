---
status: accepted
---

# The server Cart is the only source of truth for the Bag

The **Bag** renders the BFF's **Cart** and nothing else. The app keeps only a cart id; one
observable Cart feeds both the Bag screen and the **Bag badge**, and every write waits for the
server and replaces that Cart wholesale with the response. There is no local copy of the Lines, no
optimistic update and no offline Bag.

Every cart mutation returns the complete Cart, so the response is the new truth and there is
nothing to merge. Another device or the web can change the same Cart, so any local copy would go
stale against it.

## Considered options

- **Optimistic writes.** Rejected. They hide latency at the price of a rollback path and a second
  source of truth in the view.
- **A persisted mirror for offline reads.** Rejected. It brings back the local source of truth this
  design removes, and goes stale against a Cart other surfaces can change.
- **Each caller fetches its own Cart.** Rejected. The Bag screen and the Bag badge would hold
  copies that drift apart.
- **Migrate the old local bag.** Rejected. The app was unreleased, so no shopper had one.

## Consequences

- Offline, a Bag with no Cart to show is an error with retry, and a write is refused with a
  snackbar. Within a session the last good Cart stays on screen through a failed write or a failed
  read.
- The PDP's add and quantity controls disable while their write is in flight; a Bag removal has no
  such guard.
- Every cart operation, reads included, queues behind the one before it. Unordered, two adds each
  create a Cart and orphan the first Line, a remove overtaken by an add puts the removed Line back,
  and a read sent before a write can publish the older Cart after it.
- A failed quantity update re-reads the Cart: BigCommerce applies an update Line by Line and can
  fail with earlier Lines committed.
- Mutations are excluded from the retry interceptor. A retried add would raise the Line's quantity
  twice.
- The app keeps no client cache of BFF answers: every read, the Cart's included, reaches the BFF.
  A cached answer had no expiry and showed old prices, stock and Lines until relaunch.
- The BFF accepts at most 50 Lines per request, each with a quantity of 1–100. It limits neither
  the Cart itself nor a Line's running quantity, and knows nothing of stock: an over-order fails
  at the platform as a `BAD_REQUEST`. The app surfaces the rejection rather
  than enforcing the bounds itself.
- The Bag badge is summed on the client from the Cart's Lines; the BFF has no total-quantity field
  and needs none.
- An empty Bag is not a state of its own: no Cart and a Cart with no Lines render the same.
- Analytics fire only after a write succeeds.
