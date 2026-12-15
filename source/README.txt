Source of Protagonist Swap Mod Alpha 2.4, licensed GPL-3.0-or-later.

Build with cargo build --release --locked in the source directory using the
64-bit Windows Rust MSVC toolchain. The resulting DLL is
source\target\release\protagonist_swap.dll. Copy it to the repository's three
loader folders as for-CNF\winmm.dll, for-Darner\protagonist-swap.dll, and
for-VODKA\protagonist-swap.dll.

To regenerate src\roster.rs, run this command from the source directory.

  powershell -File tools\gen-roster.ps1 -People <path to modmee_people.txt>

The generator uses plugins\modmee_people.txt from Modmee Character Editor.
The roster snapshot comes from Modmee commit 744dc73b2c0776e05d58d657e622eca811c68b43.
