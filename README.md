# TikalsNotes

Sticky notes for WoW Forever. Make as many notes as you like, drag them anywhere on screen, type in them, resize, tint and lock them, or hide them and find them again in the notes overview. Notes are saved between sessions.

## Install

1. Download `TikalsNotes-<version>.zip` from the
   [latest release](https://github.com/TikalsWoWAddons/TikalsNotes/releases/latest).
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so you end up with
   `AddOns\TikalsNotes\TikalsNotes.toc`.
3. `/reload` or restart the game.

Do not use GitHub's green **Code > Download ZIP** button: that zip unpacks to a folder named
`TikalsNotes-main`, which WoW will not load unless you rename it to `TikalsNotes`.

## Usage

| Command | What it does |
| --- | --- |
| `/tn` | Open or close the notes overview |
| `/tn new [title]` | Make a new sticky note (optionally with a title) |
| `/tn show` | Show all notes on screen |
| `/tn hide` | Hide all notes (they stay in the overview) |
| `/tn options` | Open or close the options window |
| `/tn reset` | Restore the default settings (notes are kept) |

The options window and the overview can also be opened from **Game Menu → Options → AddOns → TikalsNotes**.

### Sticky notes

- **Move:** drag the title bar.
- **Resize:** drag the grip in the bottom-right corner.
- **Rename:** double-click the title bar (or edit the title in the overview). Untitled notes use their first few words as a title.
- **Lock:** the padlock in the title bar. A locked note can't be moved or resized.
- **Hide:** the `-` button. The note leaves the screen but stays in the overview.
- **Undo:** Ctrl+Z undoes your typing a word at a time, and Ctrl+Y (or Ctrl+Shift+Z) redoes it. This works in a note's text and title, in the note itself and in the overview. The history lasts until you log out or `/reload`.
- **Delete:** the `X` button. You are asked to confirm first.
- **Right-click** the title bar for rename, lock, colour, hide, overview and delete.

### Overview

The left side lists all your notes, newest edit first. A note icon marks the notes that are on screen, and hidden notes are greyed out. Click a note to read and edit it on the right. Double-click it to show or hide it. The buttons below are New note, Delete, Show on screen / Hide from screen and Options.

### Options

- **Separate notes per character:** on gives every character its own notes, off makes all characters share the account notes. Both sets are always kept, so switching back and forth loses nothing.
- **Ask before deleting:** show the confirmation popup when you delete a note.
- **Colour of new notes**, plus each note's own colour from its right-click menu.
- **Font size**, **Opacity**, **New note width / height**.
- **Show notes on screen:** show or hide all notes at once.

## Notes

- Account settings and the shared notes are saved in `TikalsNotesDB`. Per-character notes are saved in `TikalsNotesCharDB`.
- Text is saved as you type. Reset all only resets settings and never deletes notes.

## License

MIT, see [LICENSE](LICENSE).
