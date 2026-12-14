# Tasks

## 1. Printer assignment in spool detail

- [x] 1.1 Replace the 17-button grid with actual current assignment(s), explicit remove actions and a Box-grouped slot chooser; review source paths for unassigned, assigned, occupied, printing, archived and unavailable states without issuing printer commands.
- [x] 1.2 Preserve `_bind` confirmation, occupant-change and printer read-back guards through the chooser; inspect all call paths and run `flutter analyze --no-pub`.
- [x] 1.3 Update `docs/spoolman.md` slot instructions to match the controls and review the rendered copy for clear Box/position labels.

## 2. Spool lifecycle actions

- [x] 2.1 Expose archive and restore directly, remove the duplicate archived switch from the generic editor and refuse archive while assignment is present or unknown; inspect client PATCH and UI refresh paths and run `flutter analyze --no-pub`.
- [x] 2.2 Implement explicit permanent deletion through the existing Spoolman proxy with snapshot, assignment and read-back guards; inspect error/cancellation paths and run `flutter analyze --no-pub` without connecting to a printer.
- [x] 2.3 Update `docs/spoolman.md` for archive/delete consequences and verify the English instructions describe actual behavior.

## 3. Combined source verification

- [x] 3.1 Format touched Dart files, run `flutter analyze --no-pub`, `flutter build bundle --debug --no-pub`, `openspec validate streamline-spool-detail-actions --strict --no-interactive` and `git diff --check`; inspect resulting diff for unrelated files and prohibited test additions.
- [ ] 3.2 Commit and fast-forward push source changes to `krolbot/main`; verify the exact remote SHA and record CI status without building or publishing an APK.
