function mwl_write_lines(path, lines)
% Write one text line per cell element. Fails loudly if the file cannot be opened.
fid = fopen(path, 'w');
if fid < 0
    error('mwl:write', 'Cannot write %s', path);
end
for i = 1:numel(lines)
    fprintf(fid, '%s\n', lines{i});
end
fclose(fid);
end
