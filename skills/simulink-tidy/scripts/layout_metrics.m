function r = layout_metrics(m, verbose)
%LAYOUT_METRICS  Readability and integrity numbers of a loaded model, for before/after comparison.
%   r = layout_metrics(m)        quiet
%   r = layout_metrics(m, true)  also prints every check_lines finding
%   Fields
%     findings   check_lines total (pass = 0)
%     v          [overlap blockCrossing turns3+ dangling diagonal blockClash lineOverName]
%     two_bend   lines with exactly two bends (minimise, no threshold)
%     cross      check_cross: line segments over blocks they do not connect to
%     unconn     unconnected input/output ports (must not grow during a tidy)
%     core       table BlockType -> count of NON-layout blocks (must not change during a tidy)
%     layout     count of layout-only blocks (Goto, From, BusSelector, Terminator)
%   Read-only: changes nothing in the model.

if nargin < 2, verbose = false; end
[r.findings, r.v, r.two_bend] = check_lines(m, verbose);
r.cross = check_cross(m);
r.unconn = unconnected(m);
B = find_system(m, 'LookUnderMasks', 'none', 'FollowLinks', 'off', 'Type', 'Block');
bt = get_param(B, 'BlockType');
lay = ismember(bt, {'Goto', 'From', 'BusSelector', 'Terminator'});
r.layout = nnz(lay);
[u, ~, k] = unique(bt(~lay));
r.core = table(u, accumarray(k, 1), 'VariableNames', {'BlockType', 'Count'});
end

function n = unconnected(m)
n = 0;
P = find_system(m, 'LookUnderMasks', 'none', 'FollowLinks', 'off', 'FindAll', 'on', 'Type', 'port');
for p = P(:)'
    t = get_param(p, 'PortType');
    if ~any(strcmp(t, {'inport', 'outport'})), continue, end
    if get_param(p, 'Line') < 0, n = n + 1; end
end
end
