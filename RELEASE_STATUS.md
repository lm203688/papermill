# Release Status - Compile Errors: The Paper Mill

## Current state

- Book 10 of Compile Errors: Volume II
- Version: 1.0
- Bundle: com.lixing.compileerrorsthepapermill
- SKU: papermill-ios-001
- App Apple ID: 6853952528
- Version ID: 66b501bc-85fb-4c2c-b88a-8bd45b9cacbe
- Build 1 ID: c2b7be5f-cc62-4e14-8f89-be5b5c769174 (VALID, iOS 16.0)
- Submission ID: 131cd3e6-a077-49ea-84f1-f559e42b7f10
- Submission state: WAITING_FOR_REVIEW
- Submitted date: 2026-12-30T03:56:56.816Z
- App Store Connect version state: WAITING_FOR_REVIEW
- GitHub repo: https://github.com/lm203688/papermill
- Pages: https://lm203688.github.io/papermill/ (index, privacy and support return HTTP 200)
- Public App Store page (after release): https://apps.apple.com/app/id6853952528

## Completed

- Rules engine for sheet-cutting Shikaku: corner-pair rectangle definition, one-stamp and area validation, overlap rejection, named refusal reasons, placed-panel history, refused-cut turn cost and ratings.
- Deterministic 90-sheet campaign and 366-date daily generator; independent verifier passes all 456 sheets.
- Custom Godot UI: title, manual, ledger, game, mill notes, note detail, settings and daily screens.
- Rules test: 40,374 checks, 0 fails.
- UI smoke test: 1,851 checks, 0 fails, including all 90 sheets solved by pointer taps.
- 14 captures at 360x640, 360x780 and 480x640 with pointer sanity pass; 8 iPhone and 6 iPad App Store frames; 1024x1024 icon; 12 web gallery images.
- Static Pages index, privacy and support pages written with ASCII guard; local check passes and all three URLs return HTTP 200.
- GitHub CI (run 52670696986) and Pages deployment (run 52670690647) succeeded.
- ASC record created with English metadata, GAMES / GAMES_PUZZLE / GAMES_BOARD, 4+, USD 3.99, 175 territories with China mainland excluded, App Privacy published as no data collected, 14 screenshots COMPLETE, and review notes 3,724 characters.
- Review demonstration recording (105 s, 720x1280, H.264) uploaded as an ASC review attachment and asset delivery state COMPLETE.
- Xcode 27 signed archive, export and App Store Connect upload succeeded (run 52672858918); build 1 processed to VALID and was bound to version 1.0.
- Review submission created and submitted; readback confirms WAITING_FOR_REVIEW.

## Next gates

1. Monitor App Store Connect review status for 1.0 (only report on state change or page errors).
2. On READY_FOR_SALE, share https://apps.apple.com/app/id6853952528, create the Windows local backup at the standard iOS game backup directory under Desktop (ThePaperMill subfolder; zip plus extracted project, excluding .git, .godot, build caches and all secrets), update the backup manifest and checksum files, and calibrate the postmortem with real ASC data.

## Constraints

- English only across UI, comments, metadata and pages.
- Zero cost, offline, no ads, no in-app purchases, no accounts.
- Xcode 27 / iOS 27 SDK for new builds; Godot 4.8; iOS 16.0 deployment target.