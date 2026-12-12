function s = mwl_err_where(ME)
% Short "function:line" location of an error, for log lines.
s = 'unknown';
if ~isempty(ME.stack)
    s = sprintf('%s:%d', ME.stack(1).name, ME.stack(1).line);
end
end
