---
status: accepted
---

# Endpoint and feature-flag changes apply at the next launch

The app used to rebuild itself in place when the BFF endpoint or a tab-shaping feature flag
changed. That rebuild replaced the services but left the screens on the old ones, so every link
opened afterwards went nowhere (#236). We removed it: the **App composition** is built once per
process and never replaced, and anything that would change it waits for the next launch.

## Considered options

- **Rebuild in place, done properly.** One owner holds the whole App composition and swaps it in
  one step. Rejected: it keeps a permanent piece of architecture alive to save a tester one tap, and
  every shared object added later can bring the same defect back.
- **Apply a flag as soon as it is fetched.** Rejected: the tab bar is fixed at launch, so screens
  that read the flag later would disagree with it for the rest of the run.

## Consequences

- Settings → Environment saves the endpoint and closes the app. iOS cannot relaunch an app, so the
  tester reopens it. The cart id and the saved Wishlist are cleared at that next launch, before the
  services that own them are built, because they belong to the platform behind the old endpoint.
  Clearing at save could be undone by a service still running until the app closed.
- A remote flag needs two launches to show: one fetches it, the next applies it. The first launch
  after install uses the bundled values.
- The debug Feature Toggle is saved at once and applied at the next launch.
- A flag's configured value is read once per run, so every reader sees the same one. A flag set per
  Customer or guest still follows sign-in and sign-out during the run.
