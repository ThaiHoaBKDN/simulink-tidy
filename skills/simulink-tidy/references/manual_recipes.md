# Manual recipes (what the scripts do not do)

All snippets go in a function file. Re-run `layout_metrics(m)` after each change.

## Stateflow: route a transition around states instead of through them

```matlab
ch = sfroot.find('-isa', 'Stateflow.Chart', 'Path', [m '/Chart_path']);
t  = ch.find('-isa', 'Stateflow.Transition', 'LabelString', '[cond] {action;}');   % or by Source/Destination
t.SourceOClock      = 3;            % leave the source at 3 o'clock (set SourceOClock BEFORE DestinationOClock)
t.DestinationOClock = 3;            % enter the destination at 3 o'clock
t.MidPoint          = [1250 520];   % pull the curve out to a free column on the right
t.LabelPosition     = [1252 430 120 20];   % label beside the curve, not over a state
```
Export the chart (`print('-s<chart path>', '-dpng', '-r200', f)`) and look at it: there is no metric for charts.

## Add blocks after a tidy (never re-run tidy_model / row_layout)

1. Find free space: the bottom of existing blocks (`max` of Position(:,4)) or the left margin under the notes.
2. Place the new block there, its feeder tag at its left port height and its Goto at its right port height,
   so both lines are straight (`add_line(sys, srcPort, dstPort)` with port handles, not 'autorouting').
3. Re-measure; save only if dangling = 0 and unconnected ports did not grow.

## Split one big bus into the buses each subsystem uses

When every subsystem reads one huge bus (`SYS_BUS`) it is hard to see who uses what.
1. Per subsystem, list the bus elements its Bus Selectors read (`get_param(sel, 'OutputSignals')`) and map
   each to its group bus.
2. Give the subsystem one Inport per used group bus; inside, feed them to a Bus Creator `used_buses` whose
   output goes where the old single Inport went (keep the element names: inner selectors stay unchanged).
3. At the parent, one From tag per input (`from_<group>_to_<box>`); colour feedback tags.
4. Prove equality with a replay (all logged columns, max diff 0).

## Name labels and displays

- A line over a name label: move the block 20-30 px, or `ShowName off` for self-explaining blocks
  (constants, conversions, terminators). `fix_residual` does the latter automatically.
- Displays/lamps/banners without ports: keep them in one block of rows at the top-left; `fix_residual` re-packs them.

## Shared MATLAB session hygiene

- Inline MCP code runs in the base workspace: only call functions; check `evalin('base','who')` at the end.
- `onCleanup` to close only the models you loaded (`close_system(m, 0)`), to `rmpath` and to restore `pwd`.
- Never `save_system(m, otherPath)` on a loaded original: it renames the open model to the new file.
