# Avow

Build, test and release steps are in `docs/development.md`.

## Keep the user guide current

`docs/guide.md` describes how to use Avow. When a change affects something a user can see or do,
update the guide in the same pull request. This includes:

- features, shortcuts, menu items, typed syntax and settings
- defaults, and what counts toward the totals
- what archive, delete, import and export do

Before opening the pull request, read the guide sections the change touches and correct anything it
makes untrue, not only the part about the new feature.

If app code changed but users see no difference, add this line to the pull request description, with
a real reason:

    Guide: no change needed (reason)

Write it at the start of a line, without indentation. CI checks for a guide change or this line.

When reviewing a pull request, compare the diff with `docs/guide.md`. Report user-visible behavior
that the guide omits or gets wrong, and any `Guide: no change needed` reason that the diff
contradicts.
