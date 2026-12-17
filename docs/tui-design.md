# Terminal workspace

The interactive installer uses Bubble Tea v2, Bubbles v2, and Lip Gloss v2. It opens on a dashboard instead of a command prompt. Navigation, the current task, and contextual details stay visible together, and every control works with either the mouse or the keyboard.

Start it with `dx-bootstrap` or `dx-bootstrap install` in an attached terminal. The non-interactive and fallback flows are described in [quick start](quick-start.md).

## Screens

There are eight sections. Their internal names and panel titles are:

| Section | Panel title | Content |
| --- | --- | --- |
| Overview | `HOME` | Welcome text, workspace counts, the latest plan summary, and machine details. |
| Catalog | `TOOLS` | Searchable, filterable tool table with selection and a details inspector. |
| Profiles | `PROFILES` | Editable starter sets plus selection import and export. |
| Environment | `ENVIRONMENT` | Everything already detected, with paths, versions, package records, and warnings. |
| Plan | `PLAN REVIEW` | Plan items, preserved items, issues, and per-item details. |
| Sources | `ADVANCED / SOURCES` | Download policy, custom and offline sources, registry overrides, and package-manager preference. |
| Progress | `ACTIVITY` | Current operation, archive download progress, and completed results. |
| Results | `RESULTS` | Final per-tool verification and the redacted diagnostic report action. |

The sidebar lists Home, Tools, Profiles, Environment, Review plan, Activity, and Results. Tools shows the current selection count, and Review plan shows an install-count badge once a plan exists. `Advanced` expands to reveal `Source settings`; the Environment and Sources sections expand it automatically when opened.

## Layout and responsive behavior

The renderer clamps the drawing area to 24–300 columns and 12–120 rows.

- At 120 columns and 32 rows or more, three panes are shown: navigation (21 columns), the task workspace, and an inspector (31 columns).
- Otherwise, if the terminal is at least 80 columns and 24 rows, navigation (20 columns) and the task workspace are shown. Details remain in the workspace content and can be scrolled.
- Below 80 columns or below 24 rows, the app switches to one scrollable pane. If at least 56 columns and 12 content rows are available, details are appended under a `DETAILS` heading; otherwise they follow a `Selected item details:` line.

The header shows `DX  Developer workspace` and the detected platform, architecture, distribution, and shell. Below 80 columns the header shows a `[Sections]` control and the hint `Ctrl+P opens commands`. The footer carries the current status and screen-specific action buttons.

Resizing recalculates the layout and every click target.

## Navigation and keys

Global keys:

| Key | Action |
| --- | --- |
| `1` to `8` | Jump to Overview, Catalog, Profiles, Environment, Plan, Sources, Progress, or Results. |
| `Ctrl+P` | Open the command palette. |
| `?` | Open Help. |
| `q`, `Ctrl+C` | Quit. During planning or installation this also cancels the running work. |
| `Tab`, `Right` | Move focus forward. |
| `Shift+Tab`, `Left` | Move focus backward. |
| `Up`, `k` / `Down`, `j` | Move through rows. |
| `Space` | Toggle the focused row or activate the focused control. |
| `Enter` | Activate the focused control. |
| `Page Up` / `Page Down` | Scroll the current pane. |
| `Home` / `End` | Scroll to the top or bottom. |
| `r` | Refresh inventory. |
| `Esc` | Close the current dialog or cancel the current input. |

Screen-specific keys:

| Screen | Key | Action |
| --- | --- | --- |
| Tools | `f` | Focus search. |
| Tools | `[` / `]` | Previous or next category. |
| Tools | `s` | Cycle the installed-state filter: all, missing, installed. |
| Tools | `a` | Clear search, category, and state filters. |
| Tools, Profiles | `e` | Export the selection to a new JSON file. |
| Tools, Profiles | `o` | Import a selection JSON file. |
| Environment | `f` | Focus search. |
| Environment | `a` | Clear the search. |
| Plan | `p` | Build or rebuild the plan. |
| Plan | `i` | Begin approval when the plan is ready and not blocked. |
| Sources | `a` or `0` | Restore automatic policy (and `0` also restores manager order). |
| Sources | `o` | Publisher-only policy. |
| Sources | `m` | Publisher-first policy. |
| Sources | `c` | Mainland China policy. |
| Sources | `g` | Global policy. |
| Sources | `u` | Add a custom archive URL. |
| Sources | `v` | Add a registry override. |
| Sources | `l` | Add a local archive. |
| Sources | `b` | Load a signed offline bundle. |
| Sources | `x` | Clear every custom and offline override. |
| Results | `d` | Save a redacted diagnostic report. |

The Help dialog lists the core bindings and scrolls with `Up`/`k`, `Down`/`j`, `Page Up`, and `Page Down`. Close it with `?`, `Esc`, or `Enter`.

## Mouse

Mouse support is enabled through Bubble Tea's cell-motion mode. Click visible navigation entries, rows, filters, policies, and action buttons. Hovering and keyboard focus both highlight the control under the pointer or cursor.

The wheel scrolls whichever pane is under the pointer: the inspector, the main content, or a long dialog. During planning, mouse clicks and wheel events are ignored while the preview runs.

Mouse events depend on the terminal emulator. In terminals that do not send them, every section and action is still reachable from the keyboard.

## Dialogs

The command palette (`Ctrl+P`) filters a list of commands: Home, Tools, Profiles, Environment, Review plan, Activity, Results, Source settings, Search tools, Refresh inventory, Build plan, Help, and Quit. Type to filter, use the arrows to choose, and press `Enter`.

Path-input dialogs appear for selection export and import, diagnostic reports, custom sources, registry overrides, local archives, and signed bundles. Each has a title, a prompt, an input field, and Confirm and Cancel buttons. `Enter` confirms and `Esc` cancels.

## Tools and profiles

The Tools table has a selection mark, the tool name, and its status. Status labels are `Ready`, `Not installed`, `Needs repair`, `Partly installed`, `Conflicting`, `Needs review`, `Not supported`, and `Update available`. If a tool does not support this platform but a native alternative exists, the status reads `Use <alternative>` and selecting the row records that alternative.

The inspector shows the description, category, version channel, platform support, dependencies, detected instances and package records, and the proposed install method with its source, package ID, digest, or download estimate.

Profiles are starting points, not locks. Applying one or more profiles replaces the current selection with their combined tools and returns to Tools so you can edit it. Import and export use a JSON selection file.

## Environment

The Environment table lists each known tool, its status, and its ID. Search matches IDs, names, categories, states, executable names, paths, versions, instance diagnostics, and package ownership fields. The inspector shows each executable's path, version, architecture verification, and diagnostic, plus package records. A package record without a visible executable is called out and preserved.

Inventory warnings count appears in the list header; the inspector explains them.

## Plan review

Open Plan and press `p` (or activate Build plan) to build or refresh. The summary line reads like `N installs · M already satisfied · K issues`. Item rows are labeled `INSTALL`, `READY` for preserved tools, or `INCLUDED` for tools supplied by a dependency. Issues are labeled `Needs attention` or `Blocks installation`.

The inspector for an install item shows the action, version, source, package ID, install path, SHA-256 and download estimate for archives, the command, setup notes, and any PATH changes. Preserved items show their existing state. Package-manager disclosures appear at the end of the plan.

A blocked plan cannot be installed. The footer and plan screen say installation is blocked until the issue is resolved.

## Approval

Press `i` on a ready, unblocked plan or activate Review and install. If nothing needs installing, DX says so and does not open the dialog.

The approval dialog is titled `Confirm installation`. It counts package-manager operations and verified archive downloads, then lists each item with its source, install path, digest or command where applicable. It also shows the package-manager disclosure. Approve with `y` or `Enter`; cancel with `n` or `Esc`.

Approval does not install immediately. DX first refreshes inventory and rebuilds the plan with a five-minute scan timeout. If the plan changed or became blocked, it returns to Plan review with the refreshed plan and requires another approval. Only an unchanged plan starts the installation session.

## Activity and results

Activity shows how many operations completed, the current operation, and archive preparation progress with per-download byte counts and the current verification phase. Concurrent downloads are capped by `--download-concurrency` (default 3). It reports completed operations and the current task rather than inventing byte percentages.

Results lists each tool with a final state: `Installed and verified`, `Already installed`, `Kept existing tool`, `Skipped`, `Partly installed; needs attention`, or `Failed`. The inspector adds the verification version or state, source and source URL, install path, SHA-256, PATH changes, and any diagnostic.

From Results, press `d` and enter a new path to save a redacted JSON diagnostic report. Command lines and executable paths are omitted, credentials and user-directory paths are redacted, and an existing file is never overwritten.

## ASCII and color handling

`DX_ASCII` controls the Unicode fallback:

- `DX_ASCII=1`, `true`, or `yes` forces ASCII.
- `DX_ASCII=0`, `false`, or `no` forces Unicode.
- With no value, ASCII is used when `TERM=dumb`, when the platform requires it, or when `LC_ALL`, `LC_CTYPE`, or `LANG` is `C`, `POSIX`, or an ASCII locale. A UTF-8 locale selects Unicode.

On Windows, the platform check requires ASCII when neither Windows Terminal (`WT_SESSION`), `TERM`, nor ConEmu (`ConEmuANSI`) is set and the console output code page is not 65001 (UTF-8).

In ASCII mode, box borders become `+ - |`, navigation icons become `* > + o ! > x`, the ellipsis becomes `...`, arrows become `->`, and long dashes become `--` or `-`. Any remaining non-ASCII character is replaced with `?`.

DX does not implement its own `NO_COLOR` handling. It asks the terminal for its background color and chooses a dark or light palette accordingly; if the terminal does not report one, it starts with the dark palette. Colors, contrast, and font remain controlled by your terminal.

## Fallback and coverage

If Bubble Tea cannot render, DX prints the renderer error and continues in a line-oriented mode:

```text
Interactive renderer unavailable: <error>
Continuing in line-oriented terminal mode.
```

The line mode lists tools when none are preselected, asks for comma-separated IDs, prints the plan, and asks you to type `yes` to approve. It refreshes inventory before execution and asks again if the plan changed, up to three attempts. A non-TTY invocation without `--yes` exits before changes.

Automated coverage includes fresh-inventory approval, plan invalidation and blockers, line fallback, mouse navigation and selection, search and filters, advanced settings, dialog input, focus traversal, scrolling, five responsive terminal sizes, Unicode display width, ASCII fallback, and golden snapshots.
