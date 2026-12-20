@@ 6
HOW THIS FILE FITS: main.c's load() and tick() call in here; keys.c and mouse.c call the
"moving around" helpers; commands.c's answers come back to got_value/applied/got_rows/got_details;
panel_draw.c paints what this file decides. Rows, pages and tabs themselves come from conf.c.
Every row has a "Live" state (state.h) for things that change while running: its value, the picked
value, its message. Rows find their Live state by their number "idx".
@@ 18
free_live(): forget every row's live state (before building new ones after a reload).
@@ 23
add_row(): adds one row that Lantern makes itself (not from the file), e.g. an APPEARANCE row.
@@ 30
build_tabs(): makes the final list of tabs S.tabs, in this order:
1. the file's own tabs, 2. APPEARANCE (made here from the LOOK table), 3. PROBLEMS (only if there are mistakes).
If the file already has its own APPEARANCE (or MIMIC) tab, the built-in look pages are added
to the end of THAT tab instead of making a second one.
Finally every row gets a number (idx) and an empty live state.
@@ 31
groups: the APPEARANCE pages. First word = page name, the rest = look settings on it (NULL ends the list).
To move a look setting to another page, move its word here.
@@ 52
Each look setting becomes a row: "free" settings (paths, colours) are text rows; the others are choice rows
whose choices come from the LOOK table.
@@ 59
PROBLEMS: one row per mistake. A mistake reads "file:line: what's wrong"; the part before ": " becomes
the row's label (where) and the rest its help (what).
@@ 98
Number every row in order (idx 0, 1, 2, ...). The live states list has exactly one slot per row.
@@ 104
load(): read lantern.conf (again). Steps:
1. if the file doesn't exist yet, make its folders and copy the first starter lantern.conf found
   (next to the program, then /usr/local/share, then /usr/share)
2. read it with conf_load(), and add 1 to S.gen so answers for old rows are ignored
3. reset the event hooks and corners, remember each file's "last changed" time (for changed())
4. build the tabs, and only then free the old reading (screens may still point into it until now)
@@ 111
Make each folder in the path, one level at a time (like mkdir -p).
@@ 133
changed(): true if any file that was read has a different "last changed" time, or disappeared.
If no file could be read at all, it's "changed" as soon as the file exists.
@@ 141
cur_tab()/cur_page(): the open tab and page. The % (remainder) keeps the number inside the list,
so a too-big number after a reload can't point outside it. cur_page() is NULL if a tab has no pages.
live(): a row's live state. setstr(): replace a text with a copy of a new one (freeing the old).
@@ 148
read_row(): ask for a row's current value.
APPEARANCE rows just copy the look value (no command needed).
Other rows run their "read" command in the background (only one read at a time per row);
the answer goes to got_value(). "pick" (what's shown) follows the value unless the user is changing it (touched).
@@ 156
load_live_page(): a "live page" gets its rows from a command. The page is found by pointer and
its position is packed as one number: tab * 1000 + page (so pages beyond 999 per tab would be mixed up).
"loading" stops a second run while the first is going.
@@ 164
got_rows(): the live page's command answered. Each output line is "KIND|label|value|action|help":
  KIND text -> a show row; ask or secret -> a text row; anything else -> an action row
  (an action row without an action becomes a show row, since there's nothing to do).
Lines with fewer than 2 parts are skipped. If the command failed, the page shows one error row.
Live states: old slots are reused (and emptied) so the list doesn't grow each refresh; extra rows get new slots.
@@ 210
refresh_page(): read every row of the open page again (or re-run a live page's command).
@@ 217
row_by_idx(): find the row with live number IDX (searches every tab/page/row).
@@ 225
page_change(): called whenever a different page is shown.
If transitions are on (everywhere, or for "tabs" only when entering Settings / changing tab):
  1. paint the new page as a sharp picture
  2. shrink it to half size and turn it into grey levels (how bright each spot is)
  3. homes(): pick where each sand grain should land so the grains draw that picture
  4. fly the grains from where they are now to there (load_grains), then fade the sharp page in near the end
Otherwise: no sand, just show the sharp page.
@@ 233
Brightness from colour (the standard 30% red, 59% green, 11% blue mix), times how see-through it is.
In the NEGATIVE look (ink) dark letters are the ones that matter, so it's flipped.
@@ 251
go_link(): "TAB / PAGE" -> open that tab (and page, if given). Spaces around names are ignored;
names match in any capitals. With a page, the cursor goes into the rows. An unknown tab does nothing.
@@ 268
open_panel(): switch to the Settings screen, optionally at a TAB / PAGE, with sand flying in.
@@ 275
value_out(): the picked value as text. Slider values drop ".0" for whole numbers (45, not 45.000000).
@@ 281
apply_row(): what Enter does on a row. In order:
1. rows only for reading do nothing
2. "confirm" rows: the first Enter only shows "Press Enter again..." for 5 seconds
3. APPEARANCE rows: check the value and write it into lantern.conf (the file watcher then redraws)
4. link rows: open their page
5. live page rows: run the page's "do" command with the row's action (as the system if the page is admin)
6. normal rows: run "run" (actions) or "set" (others) with the picked value, in the background
The answer comes back to applied().
@@ 289
Lowercase everything after "Press Enter again to " (21 letters) so the label reads like a sentence.
@@ 334
got_value(): a read command answered. How the output becomes the value depends on the row kind:
  show -> all output on one line (runs of spaces/newlines become one space)
  toggle -> "on" words (is_on) mean the first choice; or an exact choice name
  slider/meter -> the first number in the output
  table/note -> every line, as it is
  choice -> an exact choice; else the choice whose number is nearest; else the text itself
  others -> the first line
If the read failed, the value is cleared and the error shown under the row.
@@ 367
applied(): a set/run command answered. The message under the row becomes:
  ok: "✓ " + its last printed line, or the label (actions and secrets: a secret value never shows),
      or "label: value"
  failed: its error line (or "it didn't work")
Then the value is read again so the row shows what is really in force now.
A live page is re-loaded instead, and the message goes into the footer (the rows get rebuilt).
@@ 392
row_selectable(): sections, notes and tables are only for reading; the cursor skips them.
@@ 394
next_row(): the next row the cursor may stand on, going down (+1) or up (-1), wrapping around the end.
dir 0: the first one from FROM onward. -1: there's none on this page.
@@ 405
focus_first_row(): move the cursor from the page list into the rows (if any row can be stood on).
@@ 410
next_page(): the next page in the left list, wrapping around; sub-pages are skipped (they aren't listed there).
@@ 420
page_index(): a page's position by name (any capitals), or -1.
@@ 426
root_page(): climb from a sub-page to its parent, the parent's parent, ... (at most 8 steps,
so a page that is its own parent can't loop forever).
@@ 432
panel_up(): Back from a sub-page: go to its parent page and put the cursor on the link row
that leads to the sub-page we just left. On a top page, Back just moves the cursor out to the page list.
@@ 446
details_tick(): every frame. If the chosen row has a "details" command, and the right pane is on screen,
and it's due, run it in the background. Only the chosen row's details are ever read.
@@ 456
got_details(): keep the details output for the pane; read again after details_every seconds (5 if unset).
A failed read waits 30 seconds before trying again.
