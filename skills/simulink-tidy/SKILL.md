---
name: simulink-tidy
description: Make a Simulink model easy to read - blocks in rows left to right, short straight lines, no crossings, tags at the ports, compact logging box - and prove it with counted metrics (check_lines 7 defects, check_cross, unconnected ports, unchanged core block counts). Use when the user asks to tidy, clean up, rearrange or make readable a Simulink diagram, when lines overlap or cross blocks, or to measure how readable a model is. Works on any model (MATLAB/Simulink via the MATLAB MCP server).
---

# simulink-tidy

Tested: R2024b Update 6. A 200-block controller model with 15 subsystems and a 188-signal logging box
went from 411 findings (154 overlapping lines, 41 lines through blocks, 140 lines with 3+ bends, 19 block
clashes, 57 lines over names, 553 two-bend lines) to 0 findings and 5 two-bend lines in about 8 s, with
the same core blocks and 0 unconnected ports. A replay of 5 recorded runs on a model tidied with the same
tools gave max difference 0 on all logged signals.

## Scripts (`scripts/`, add to the path for the session, remove after)

| Script | Does |
|---|---|
| `layout_metrics(m)` | read-only numbers: check_lines findings + vector, two-bend lines, check_cross, unconnected ports, core block counts |
| `tidy_model(m, opts)` | whole model: compact_logging on log boxes, tidy_sub on every plain subsystem (deepest first), then the root; prints before/after; `rep.ok` integrity flag. Does not save |
| `fix_residual(m)` | clears what tidy_model typically leaves: names struck by lines (ShowName off on Constant/conversion-type blocks) and overlapping port-less blocks (displays, lamps: re-packed in rows). Each change is undone if findings grow. Does not save |
| `tidy_sub(sys, names)` | one subsystem: flat_select, notes top-left, row_layout |
| `row_layout(sys, top, rowmax, names)` | the layout engine (rules in its header) |
| `flat_select(sys)` | chains of Bus Selectors -> one selector per user block |
| `compact_logging(lg)` | big run-log Mux box -> a few Bus Selectors, straight lines, one bus trunk |
| `check_lines(m, verbose)` | the 7 defects (pass = 0) + two-bend count; `verbose` lists each |
| `check_cross(m)` | line segments over blocks they do not connect to |
| `check_tags(m)` | tag names that are not signal names, duplicate tags, Goto without From, To Workspace count |

`opts` of tidy_model: `.order` (root blocks in this order, e.g. execution order), `.logging` (log boxes, default
auto-detect), `.skip` (subsystems to leave alone), `.root` (false = keep the root as is).

## Workflow

1. **Ask before touching the user's model.** Find the project rules (CLAUDE.md etc.): version gates, folders
   that must not be edited, "never run/sim", one model open at a time. Prefer working on a copy in a work folder.
2. **Never close or save a model you did not load.** `bdIsLoaded`, `get_param(m,'Dirty')` first. If the user
   has it open, ask them to close it.
3. **Backup** with a timestamp (`backup/<name>_YYYYMMDD_HHMMSS.slx`) and record SHA-256 before and after.
4. Write a **function file** (never inline code in the MCP: it runs in the base workspace of a shared session
   and leaves variables). It should: `load_system`, `onCleanup(@() close_system(m, 0))`, `addpath(scripts)` with
   `onCleanup(rmpath)`, then:
   ```matlab
   rep = tidy_model(m);              % or tidy_model(m, struct('order', {{'A','B','C'}}))
   fx  = fix_residual(m);
   a   = layout_metrics(m);
   ok  = rep.ok && a.v(4) == 0 && a.unconn <= rep.before.unconn && isequal(a.core, rep.before.core);
   if ok, save_system(m); end        % its own file only; never save_system(m, otherPath) on the original
   ```
5. **Run tidy_model ONCE** on an untidied diagram. `row_layout` is not idempotent: running it again on its
   own output once left 52 dangling lines. To redo, restore the backup first. After a tidy, add new blocks
   **by hand** in free space (see references/manual_recipes.md) and re-measure.
6. **Prove behaviour did not change.** Layout steps only move blocks, replace Bus Selector chains and add
   Goto/From pairs, but check it: if the project has a simulation/replay harness, run it before and after and
   compare all logged signals (target max diff 0). Otherwise at least `layout_metrics` (core counts equal,
   unconnected ports not grown) and an update-diagram compile, if the user allows it.
7. **Fix by hand what the tools do not enter**: Stateflow charts, MATLAB Function blocks, masked subsystems,
   library links (recipes in references/manual_recipes.md). Re-run `layout_metrics` after each step.
8. Report the before/after table (findings by type, two-bend lines, check_cross, unconnected ports) and export
   a PNG of the root and the main subsystems (`print('-s<sys>', '-dpng', '-r200', file)`) so the user can see it.
9. At the end: `evalin('base','who')` shows nothing new, pwd restored, only the models you loaded closed.

## Conventions the tools follow (keep them when editing by hand)

- Signal flow left to right in rows, block tops aligned, 30 px per port so equal port numbers line up.
- Every input port has its feeder right at its left (From tag, Constant, Inport or a Bus Selector whose outputs
  sit at the port heights); every output port has its Goto / Terminator / Outport right at its right.
- Tag name = signal name; one signal, one tag; several From blocks may read one tag; no Goto without a From.
- Notes (annotations) top-left, blocks below them.
- Feedback (a signal from a block further right in the execution order): mark its From tag (e.g. orange background).
- Target 0 or 1 bend per line; two-bend lines are counted and minimised.

## Known limits

- Auto-detected log box = a subsystem with one Inport whose largest Mux (>= 10 inputs) is fed only by Bus
  Selectors, Constants or 1-in/1-out blocks fed by a Bus Selector (>= 80 % selectors). Other boxes with a big
  Mux are tidied normally; pass `.logging` to override.
- `fix_residual` only hides names of Constant / DataTypeConversion / Gain / Terminator / Ground / Display blocks;
  other struck names are reported in `rep.left` for a manual move.
- Tag names generated from block names (`x_1` ...) are reported by `check_tags` but not renamed.
