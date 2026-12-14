# Tasks

## 1. Printer assignment in spool detail

- [x] 1.1 Read and validate Moonraker box count, online flags and physical insertion separately from all Spoolman assignments; fail closed on missing or contradictory topology, retaining assignments in offline boxes and across all slot IDs.
- [x] 1.2 Show actual assignments including offline boxes; choose only online Box A–D positions and external slot 16, distinguishing physical insertion from an absent Spoolman mapping.
- [x] 1.3 Preserve `_bind` confirmation, printing, occupant-change and read-back guards, recheck online availability for new assignments and allow guarded removal of offline assignments.
- [x] 1.4 Update `docs/spoolman.md` and RU/EN copy for the actual topology and slot labels; review assigned, unassigned, occupied, offline, printing, archived and unavailable states without printer writes.

## 2. Spool lifecycle actions

- [x] 2.1 Expose archive and restore directly, remove the duplicate archived switch from the generic editor and refuse archive while assignment is present or unknown; inspect client PATCH and UI refresh paths and run `flutter analyze --no-pub`.
- [x] 2.2 Implement explicit permanent deletion through the existing Spoolman proxy with snapshot, assignment and read-back guards; inspect error/cancellation paths and run `flutter analyze --no-pub` without connecting to a printer.
- [x] 2.3 Update `docs/spoolman.md` for archive/delete consequences and verify the English instructions describe actual behavior.

## 3. Combined source verification

- [x] 3.1 Format touched Dart files, run `flutter analyze --no-pub`, `flutter build bundle --debug --no-pub`, `openspec validate streamline-spool-detail-actions --strict --no-interactive` and `git diff --check`; inspect resulting diff for unrelated files and prohibited test additions.
- [x] 3.2 Commit and fast-forward push source changes to `krolbot/main`; verify the exact remote SHA and record CI status without building or publishing an APK.
