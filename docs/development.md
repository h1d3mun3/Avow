# Development

## Requirements

- A Mac with Apple silicon running macOS 26.0 or later (Intel Macs are not supported; see
  [the decision](decisions/0003-drop-intel.md))
- Xcode 26 or later

## Build and test

```sh
git clone https://github.com/h1d3mun3/Avow.git && cd Avow

# Build the app
xcodebuild build -scheme Avow -destination 'platform=macOS'

# Run the tests
xcodebuild test -scheme Avow -destination 'platform=macOS'
```

To build without a signing certificate, add `CODE_SIGNING_ALLOWED=NO` to the `xcodebuild` command.
Opening `Avow.xcodeproj` in Xcode and running it (⌘R) works too.

CI builds and tests every pull request and every push to `main`.

## Making a change

A pull request that changes behaviour users can see updates the [user guide](guide.md) in the same
pull request. CI fails when code under `Avow/` changes but the guide doesn't. If users see no
difference, say why on a line of its own in the pull request description:

```
Guide: no change needed (reason)
```

Design decisions, and what would make them worth revisiting, are recorded in
[`decisions/`](decisions/).

## Scripts

Run both from the repository root.

- `python3 scripts/gen_avow_icon.py` regenerates the app icon (`Avow/Resources/Avow.icon`), the menu
  bar images and the `Now` color from the design values at the top of the file. Apple doesn't
  document the icon format, so open the result in Icon Composer and check every appearance.
- `./scripts/package-dmg.sh` packages a signed, notarized `Avow.app` into a distributable DMG. It
  looks for `Avow.app` in the current directory unless you pass a path.

## Release

1. On the updated `main`, compare what was merged since the last release with the
   [user guide](guide.md). If anything users can see is missing or wrong, fix the guide first:

   ```sh
   git log --first-parent --merges --format='%s: %b' v<previous>..main
   ```

2. Open a pull request that changes `MARKETING_VERSION` in `Avow.xcodeproj` to the new version. It
   appears four times: Debug and Release, for the app and the tests. Merge it.
3. On the updated `main`, choose **Product > Archive** in Xcode. In the Organizer, choose
   **Distribute App > Direct Distribution**, which signs and notarizes the app.
4. Export `Avow.app` to the repository root. `.gitignore` covers `*.dmg` and `*.xcarchive` but not
   `.app`, so don't commit it; delete it once the DMG is made.
5. Make `Avow-<version>.dmg`. The version comes from the app itself, so the file name also confirms
   that you exported the right build.

   ```sh
   ./scripts/package-dmg.sh
   ```

6. Publish a GitHub release tagged `v<version>` from `main`, with generated notes and the DMG
   attached:

   ```sh
   gh release create v<version> Avow-<version>.dmg --target main --title v<version> --generate-notes
   ```
