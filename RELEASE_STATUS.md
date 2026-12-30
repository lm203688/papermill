# Release Status - Compile Errors: The Paper Mill

## Current state

- Book 10 of Compile Errors: Volume II
- Version: 1.0
- Bundle: com.lixing.compileerrorsthepapermill
- App Apple ID: not yet assigned
- App Store Connect status: not yet created
- GitHub repo: pending push to lm203688/papermill
- Pages: https://lm203688.github.io/papermill/ (pending)

## Completed

- Rules engine for sheet-cutting Shikaku: corner-pair rectangle definition, one-stamp and area validation, overlap rejection, named refusal reasons, placed-panel history, refused-cut turn cost and ratings.
- Deterministic 90-sheet campaign and 366-date daily generator; independent verifier passes all 456 sheets.
- Custom Godot UI: title, manual, ledger, game, mill notes, note detail, settings and daily screens.
- Rules test: 40,374 checks, 0 fails.
- UI smoke test: 1,851 checks, 0 fails, including all 90 sheets solved by pointer taps.
- 14 captures at 360x640, 360x780 and 480x640 with pointer sanity pass; 8 iPhone and 6 iPad App Store frames; 1024x1024 icon; 12 web gallery images.
- Static Pages index, privacy and support pages written with ASCII guard.

## Next gates

1. Run check_pages.py locally and fix any failure.
2. Push to GitHub lm203688/papermill, enable Pages, run papermill-ci and verify three pages return HTTP 200.
3. Register bundle ID and create the ASC app record, then metadata, price, 4+, privacy, availability, screenshots, build 1, review recording, review notes and submission.
4. After READY_FOR_SALE, create the Windows local backup under the iOS games backup folder at Desktop/iOS backups/GameBackups/ThePaperMill (zip plus extracted project, excluding .git, .godot, build caches and all secrets), update backup manifest and checksum files, and calibrate the postmortem with real ASC data.

## Constraints

- English only across UI, comments, metadata and pages.
- Zero cost, offline, no ads, no in-app purchases, no accounts.
- Xcode 27 / iOS 27 SDK for new builds; Godot 4.8; iOS 16.0 deployment target.