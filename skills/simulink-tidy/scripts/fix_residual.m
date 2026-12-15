function rep = fix_residual(m, ncol)
%FIX_RESIDUAL  Clear the two findings tidy_model typically leaves. Does NOT save.
%   rep = fix_residual(m)        ncol = 4 columns for the port-less block grid
%   1. [line over name]  the block whose name label a foreign line strikes gets ShowName 'off'
%      (only Constant, DataTypeConversion, Gain, Terminator, Ground, Display blocks; others are reported)
%   2. [block overlap]   when both blocks have no ports (displays, lamps, scopes without inputs ...),
%      every port-less block of that system is re-packed in rows (reading order) inside the old
%      group width (at least ncol typical blocks wide), from the top-left corner of the old group
%   Each step is kept only if check_lines findings do not grow; otherwise it is undone.
%   rep.changed lists what was changed, rep.left what is still to fix by hand.

if nargin < 2, ncol = 4; end
SAFE = {'Constant', 'DataTypeConversion', 'Gain', 'Terminator', 'Ground', 'Display'};
rep.changed = {}; rep.left = {};
[n0, ~] = findings(m);
txt = evalc('check_lines(m, true);');
L = strsplit(txt, newline);

% 1. names struck by a line
for i = 1:numel(L)
    t = regexp(L{i}, '\(line over name\)\s+(\S+)\s+.*->\s{2}(.+) name\s*$', 'tokens', 'once');
    if isempty(t), continue, end
    b = [t{1} '/' strtrim(t{2})];
    if getSimulinkBlockHandle(b) < 0, rep.left{end+1} = L{i}; continue, end %#ok<AGROW>
    if ~any(strcmp(get_param(b, 'BlockType'), SAFE)), rep.left{end+1} = L{i}; continue, end %#ok<AGROW>
    set_param(b, 'ShowName', 'off');
    if findings(m) > n0
        set_param(b, 'ShowName', 'on'); rep.left{end+1} = L{i}; %#ok<AGROW>
    else
        n0 = findings(m); rep.changed{end+1} = ['ShowName off: ' b]; %#ok<AGROW>
    end
end

% 2. overlapping port-less blocks -> grid
done = {};
for i = 1:numel(L)
    t = regexp(L{i}, '\[block overlap\]\s+(\S+)\s+blocks : (.+?)\s+/\s+(.+?)\s*$', 'tokens', 'once');
    if isempty(t), continue, end
    sys = t{1};
    a = [sys '/' t{2}]; b = [sys '/' t{3}];
    if getSimulinkBlockHandle(a) < 0 || getSimulinkBlockHandle(b) < 0 || nports(a) > 0 || nports(b) > 0
        rep.left{end+1} = L{i}; continue %#ok<AGROW>
    end
    if any(strcmp(sys, done)), continue, end
    done{end+1} = sys; %#ok<AGROW>
    B = find_system(sys, 'SearchDepth', 1, 'LookUnderMasks', 'all', 'Type', 'Block');
    B = B(~strcmp(B, sys));
    B = B(cellfun(@nports, B) == 0);
    P = cell2mat(get_param(B, 'Position'));
    B0 = B; old = P;                                % for undo
    [~, k] = sortrows([P(:, 2), P(:, 1)]); B = B(k); P = P(k, :);   % reading order
    % shelf packing in reading order inside the old group width: rows left to right,
    % 50 px between blocks, row height = tallest block + 40 px (name label below)
    x0 = min(P(:, 1)); y0 = min(P(:, 2));
    W = max(max(P(:, 3)) - x0, ncol * (median(P(:, 3) - P(:, 1)) + 50));
    x = x0; y = y0; rh = 0;
    for j = 1:numel(B)
        pw = P(j, 3) - P(j, 1); phh = P(j, 4) - P(j, 2);
        if x > x0 && x + pw > x0 + W, x = x0; y = y + rh + 40; rh = 0; end
        set_param(B{j}, 'Position', [x, y, x + pw, y + phh]);
        x = x + pw + 50; rh = max(rh, phh);
    end
    if findings(m) > n0 - 1                          % no gain -> undo
        for j = 1:numel(B0), set_param(B0{j}, 'Position', old(j, :)); end
        rep.left{end+1} = L{i}; %#ok<AGROW>
    else
        n0 = findings(m);
        rep.changed{end+1} = sprintf('re-packed %d port-less blocks: %s', numel(B), sys); %#ok<AGROW>
    end
end
rep.findings = findings(m);
fprintf('fix_residual: %d change(s), findings now %d\n', numel(rep.changed), rep.findings);
for i = 1:numel(rep.changed), fprintf('  + %s\n', rep.changed{i}); end
for i = 1:numel(rep.left), fprintf('  left: %s\n', strtrim(rep.left{i})); end
end

function [n, v] = findings(m)
n = 0; v = []; %#ok<NASGU>
evalc('[n, v] = check_lines(m);');
end

function n = nports(b)
ph = get_param(b, 'PortHandles');
n = numel(ph.Inport) + numel(ph.Outport) + numel(ph.Enable) + numel(ph.Trigger) + numel(ph.LConn) + numel(ph.RConn);
end
