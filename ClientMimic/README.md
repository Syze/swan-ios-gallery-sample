# Client mimic

Runs the client's frozen `PhotoVirtualTryOnViewController.swift` (received 2026-12-10) against a
newer Swan page, so a page release can be checked against the native code they actually ship.
They can change only `sdkURL`.

| Scheme | App on phone | Controller |
|---|---|---|
| `ClientMimic` | Mimic V | `Verbatim/`: the client's file; the 3 H&M `import` lines are commented out, so line numbers match theirs |
| `ClientMimic Instrumented` | Mimic I | `Instrumented/`: the same file plus logging; every added line ends in `// MIMIC` |

`diff Verbatim/PhotoVirtualTryOnViewController.swift Instrumented/PhotoVirtualTryOnViewController.swift`
shows only added lines.

- `Shared/HMShims.swift`: stand-ins for H&M's `FabricResources`, `HMAssets`, `Log` and
  `VirtualTryOnConfiguration.normalizedGender`. None of them touch the scan.
- `Shared/MimicConfig.swift`: the page URL (`v1.3.46` on the sandbox CDN) and the values passed
  in, copied from photoApp's settings: shop `swantestflight`, gender nil, height nil, the same theme,
  `monthsBack` left at the client's default of 6.
- `Shared/MimicHost.swift`: the host. It signs in with photoApp's `SwanSession.swift` (sandbox),
  builds the `Configuration` and presents the controller. It has two switches: Safari Web
  Inspector, and saving face crops to Documents (read them in Finder → iPhone → Files → Mimic).

## Run

Open the workspace, pick a scheme and your iPhone, and run. Both apps install next to photoApp
(bundle ids `…clientmimic` / `…clientmimic-instrumented`). If Xcode asks, pick your team.
In the Instrumented build, filter the Xcode console on `[mimic]`. You get one line per photo
with the gate that dropped it, or its face distance against the 0.78 threshold, then a `SUMMARY` line.

To try another page version, change `MimicConfig.sdkURL`.
