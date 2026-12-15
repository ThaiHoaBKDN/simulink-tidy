# simulink-tidy

A Claude Code skill (packaged as a plugin) that makes Simulink diagrams easy to read and proves it with numbers:
blocks in rows left to right, short straight lines, no crossings, From/Goto tags at the ports, a compact logging
box, and a before/after report of seven counted layout defects.

Example: a 200-block controller model with 15 subsystems and a 188-signal logging box went from 411 findings
(154 overlapping lines, 41 lines through blocks, 140 lines with 3+ bends, 19 block clashes, 57 lines over names)
to 0 in about 8 s, with the same core blocks and no unconnected ports.

## Requirements
- MATLAB + Simulink (tested on R2024b Update 6) and the MATLAB MCP server connected to Claude Code.
- The scripts only move blocks, replace Bus Selector chains and add Goto/From pairs. Always run on a copy or
  after a backup, and check behaviour (replay/simulation) before using the tidied model.

## Install
**As a plugin (any machine, updates with `/plugin update`)** - the repository is private, so the machine needs
GitHub access (`gh auth login` or a git credential):
```
/plugin marketplace add ThaiHoaBKDN/simulink-tidy
/plugin install simulink-tidy@simulink-tidy
```
**As a plain skill:** copy `skills/simulink-tidy/` to `~/.claude/skills/simulink-tidy/`
(Windows: `C:\Users\<user>\.claude\skills\simulink-tidy\`). Use one of the two ways, not both.

Optional, in `~/.claude/CLAUDE.md`, to prefer this skill over other layout skills:
```
For Simulink tidy/readability use the simulink-tidy skill; after any layout change, measure with layout_metrics.
```

## Use
Ask Claude "tidy this Simulink model" or call `/simulink-tidy`. The workflow (backup, run once, integrity check,
manual fixes for charts and MATLAB Function blocks, report) is in `skills/simulink-tidy/SKILL.md`.

| Script | Does |
|---|---|
| `tidy_model(m, opts)` | whole model: logging boxes, every plain subsystem (deepest first), root; before/after table; `rep.ok` |
| `fix_residual(m)` | names struck by lines, overlapping port-less blocks |
| `layout_metrics(m)` | read-only numbers for before/after |
| `tidy_sub`, `row_layout`, `flat_select`, `compact_logging` | layout building blocks |
| `check_lines`, `check_cross`, `check_tags` | counted checks (pass = 0) |

## License
MIT (see LICENSE).
