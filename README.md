# Levelmate Bars – unit frames for WoW Forever

Player, target, pet and enemy bars in five looks – pick one on first start or build your own.

## Features
- Five designs: Clean & flat, Segmented, Rings, Levelmate Gold, Classic
- Custom editor with live preview: templates, sizes, surfaces, colours, text
- Save up to six looks and share them as a code
- Enemy nameplates in your look or their own style (incl. Compact)
- Experience bar with rested bonus, your DoTs under the target frame
- Move bars via right-click menu, Blizzard's Edit Mode or Alt + drag
- English & German

## Download
CurseForge: https://www.curseforge.com/wow/addons/levelmate-bars

## Commands
`/lmb` · `/lmb pick` · `/lmb move` · `/lmb reset`

## Community
Discord: https://discord.gg/juDfJuPgw – help, bug reports, ideas
Part of the Levelmate family: https://github.com/Levelmate/Levelmate

## Releasing (for the author)
1. Bump the version in `LevelmateBars.toc` (`## Version:`) and `Core.lua` (`ns.version`).
2. Add a section `Levelmate Bars X.Y.Z` at the top of `CHANGELOG.txt`.
3. Push a tag `vX.Y.Z` – the GitHub Action builds the ZIP, creates a GitHub release and uploads it to CurseForge.

One-time setup: repository secret `CF_API_TOKEN` (CurseForge API token from https://authors.curseforge.com/account/api-tokens).
Test run without publishing: Actions → Release → Run workflow (dry run).

Font: Poppins, SIL Open Font License (see `Media/Fonts/Poppins-LICENSE.txt`).
