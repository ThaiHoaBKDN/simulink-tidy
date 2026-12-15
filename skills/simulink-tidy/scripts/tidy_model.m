function rep = tidy_model(m, opts)
%TIDY_MODEL  Tidy every plain subsystem of a loaded model, then the root. Does NOT save.
%   rep = tidy_model(m)
%   rep = tidy_model(m, opts)   opts fields (all optional)
%     .order    cell of root-level block names, placed first and in this order (e.g. execution order)
%     .logging  cell of subsystem paths (relative to m) to lay out with compact_logging.
%               Default: auto = every subsystem with exactly one Inport whose largest Mux has >= 10
%               inputs, >= 80 % fed by Bus Selectors and the rest by Constants or by 1-in/1-out blocks
%               fed by a Bus Selector (the compact_logging precondition)
%     .skip     cell of subsystem paths (relative to m) to leave untouched (their children too)
%     .root     false -> do not tidy the root level (default true)
%
%   Steps: metrics before -> compact_logging on log boxes -> tidy_sub on every plain subsystem,
%   deepest first -> tidy_sub on the root -> metrics after. Charts, MATLAB Function blocks, masked
%   subsystems and library links are not entered (fix those by hand).
%
%   RUN ONCE on an untidied diagram. row_layout is not idempotent: re-running it on its own output
%   can leave dangling lines. To redo, revert the file from the backup first.
%   rep.ok is false when dangling lines appear, unconnected ports grow, or the non-layout block
%   counts change; then do NOT save, close with close_system(m, 0) and restore the backup.

if nargin < 2, opts = struct(); end
if ~isfield(opts, 'order'), opts.order = {}; end
if ~isfield(opts, 'skip'), opts.skip = {}; end
if ~isfield(opts, 'root'), opts.root = true; end
skip = cellfun(@(s) [m '/' s], opts.skip, 'UniformOutput', false);

rep.before = layout_metrics(m);
S = plain_subsystems(m, skip);                         % outer first
if isfield(opts, 'logging')
    logb = cellfun(@(s) [m '/' s], opts.logging, 'UniformOutput', false);
else
    logb = S(cellfun(@is_log_box, S));
end
rep.logging = logb;
for i = 1:numel(logb), compact_logging(logb{i}); end
inLog = @(s) any(strcmp(s, logb)) || any(startsWith(s, strcat(logb, '/')));
done = {};
for i = numel(S):-1:1                                  % deepest first
    if inLog(S{i}), continue, end
    tidy_sub(S{i}); done{end+1} = S{i}; %#ok<AGROW>
end
if opts.root
    if isempty(opts.order), tidy_sub(m); else, tidy_sub(m, opts.order); end
end
rep.tidied = done;
rep.after = layout_metrics(m);
b = rep.before; a = rep.after;
rep.ok = a.v(4) == 0 && a.unconn <= b.unconn && isequal(b.core, a.core);
fprintf('%-22s %8s %8s\n', 'metric', 'before', 'after');
nm = {'findings', 'overlap', 'block crossing', 'turns >= 3', 'dangling', 'diagonal', 'block clash', ...
      'line over name', 'two-bend lines', 'check_cross', 'unconnected ports', 'layout blocks'};
vb = [b.findings, b.v, b.two_bend, b.cross, b.unconn, b.layout];
va = [a.findings, a.v, a.two_bend, a.cross, a.unconn, a.layout];
for k = 1:numel(nm), fprintf('%-22s %8d %8d\n', nm{k}, vb(k), va(k)); end
fprintf('core block counts unchanged: %d | tidied %d subsystems, %d log boxes | ok = %d\n', ...
        isequal(b.core, a.core), numel(done), numel(logb), rep.ok);
if ~rep.ok, warning('tidy_model:notOk', 'Integrity check failed: do NOT save; close_system(m, 0) and restore the backup.'); end
end

function S = plain_subsystems(m, skip)
% plain subsystems (no charts, MATLAB Function blocks, masks, library links), outer first
A = find_system(m, 'LookUnderMasks', 'none', 'FollowLinks', 'off', 'BlockType', 'SubSystem');
S = {};
for i = 1:numel(A)
    s = A{i};
    if any(strcmp(s, skip)) || any(startsWith(s, strcat(skip, '/'))), continue, end
    if ~strcmp(get_param(s, 'SFBlockType'), 'NONE') || strcmp(get_param(s, 'Mask'), 'on') || ...
       ~strcmp(get_param(s, 'LinkStatus'), 'none'), continue, end
    S{end+1} = s; %#ok<AGROW>
end
[~, k] = sort(cellfun(@(s) numel(strfind(s, '/')), S));   % outer first
S = S(k);
end

function tf = is_log_box(s)
tf = false;
if numel(find_system(s, 'SearchDepth', 1, 'BlockType', 'Inport')) ~= 1, return, end
mx = find_system(s, 'SearchDepth', 1, 'BlockType', 'Mux');
if isempty(mx), return, end
n = cellfun(@(b) numel(get_param(b, 'PortHandles').Inport), mx);
[n, k] = max(n);
if n < 10, return, end
ph = get_param(mx{k}, 'PortHandles'); nsel = 0;
for p = ph.Inport                                      % compact_logging precondition, every input:
    l = get_param(p, 'Line'); if l < 0, return, end    % a Bus Selector, a Constant, or a 1-in/1-out
    s = get_param(l, 'SrcBlockHandle');                % block fed by a Bus Selector
    switch get_param(s, 'BlockType')
        case 'BusSelector', nsel = nsel + 1;
        case 'Constant'
        otherwise
            q = get_param(s, 'PortHandles');
            if numel(q.Inport) ~= 1 || numel(q.Outport) ~= 1, return, end
            li = get_param(q.Inport(1), 'Line');
            if li < 0 || ~strcmp(get_param(get_param(li, 'SrcBlockHandle'), 'BlockType'), 'BusSelector'), return, end
    end
end
tf = nsel >= 0.8 * n;
end
