# Komunalka — Flutter UI migration (experimental)
This directory is an independent GPL-3.0 Flutter migration of the utility calculator. The existing web implementation is unchanged.

## Upstream attribution
Cashew, James Kokoska and contributors: https://github.com/jameskokoska/Cashew/tree/9cfbe50c16d95429891d44faf5f2c77a3abdb93b
Original GPL-3.0 license included in LICENSE. The extracted widgets in lib/cashew retain their original class names and motion implementations. The compat adapter substitutes only application settings, platform helpers and UI color roles. CountNumber uses local currency precision instead of a wallet Provider. TextFont uses Flutter's default selection menu. No proprietary Avenir font files are copied.

This first commit contains the UI primitives only; the app, platform setup and tests follow separately. Do not treat this directory as a released APK.
