# Compile Errors: Recompile

A single-player puzzle game for iPhone and iPad. Ten pages of an archive manuscript
were torn apart; two neighbouring shards of the same weight knit into the next
weight, two leaves make a whole page, and every page is either filed into the
manuscript or burned for ink.

- Bundle ID: `com.lixing.compileerrorsrecompile`
- iOS 17.0+, portrait on iPhone, any orientation on iPad
- Offline. No accounts, no ads, no in-app purchases, no network requests.

## Layout

```
Sources/Core/Models.swift      rules, weights, chapter text, seeded RNG, board geometry
Sources/Core/Engine.swift      RecompileGame: bench state, knitting, ink, crates, verdict
Sources/Core/Progress.swift    best score / runs / recompilations in UserDefaults
Sources/UI/Theme.swift         bench palette and shared parts
Sources/UI/DeskView.swift      the bench, the action bar, the closing report
Sources/App.swift              entry, home screen, `--screen=` preview routes
Tests/RecompileEngineTests.swift
docs/                          GitHub Pages: game page, privacy, support
```

## Rules the engine actually enforces

| Rule | Value |
| --- | --- |
| Bench | 5 × 5 = 25 cells |
| Weights | shard I → II → III → whole page (2 → 1 each step) |
| Knitting | 4-neighbour only, same weight, page never knits |
| Ink paid per knit | next weight − 1 (1 / 2 / 3) |
| Wipe cost | 1 ink (2 for a whole page) |
| Crates | 14, four sheets each, mix 60 / 30 / 10 of I / II / III |
| Lost sheet | +3 pollution, when a crate cannot fit on the bench |
| Burn a page | +4 ink, +5 pollution |
| Chapters | two filed pages each, five chapters |
| End of run | ten pages filed, or crates empty with no knittable pair |
| Score | `pages×12 + chapters×10 + ink×2 − pollution×2` |

## CI

- `build.yml` — unsigned simulator + device builds on every push to `Sources`, `Resources`, `project.yml`.
- `tests.yml` — unit tests for the rules above on an iPhone simulator.
- `shots.yml` — manual; captures `--screen=home|bench|page|chapter|report|scattered` on iPhone and iPad.

Screenshots are committed under `shots/` so the App Store Connect upload can pull
them over raw HTTPS.
