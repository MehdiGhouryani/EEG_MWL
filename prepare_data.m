function prepare_data(zipPath)
% Unzip the downloaded STEW zip and copy subXX_lo/hi.txt (+ ratings.txt) into data\STEW.
% Usage: prepare_data('C:\Users\you\Downloads\STEW Dataset.zip')
cfg = setup_project(false);
if ~strcmp(cfg.dataset,'STEW')
    error('prepare_data:dataset','prepare_data requires STEW mode.');
end
mwl_log('INIT', 'prep');
if nargin < 1 || ~isfile(zipPath)
    error('prepare_data:zip', 'Give the full path of the downloaded zip file.');
end

tmp = tempname;
mkdir(tmp);
cleanup = onCleanup(@() rmdir(tmp,'s'));
unzip(zipPath, tmp);
hit = dir(fullfile(tmp, '**', 'sub*_*.txt'));
if isempty(hit)                                  % the zip may contain another zip
    inner = dir(fullfile(tmp, '**', '*.zip'));
    for k = 1:numel(inner)
        unzip(fullfile(inner(k).folder, inner(k).name), tmp);
    end
    hit = dir(fullfile(tmp, '**', 'sub*_*.txt'));
end
if isempty(hit)
    error('prepare_data:empty', 'No subXX_lo/hi.txt files found inside %s.', zipPath);
end

if ~isfolder(cfg.dataDir)
    mkdir(cfg.dataDir);
end
for k = 1:numel(hit)
    copyfile(fullfile(hit(k).folder, hit(k).name), cfg.dataDir);
end
rat = dir(fullfile(tmp, '**', 'ratings.txt'));
if ~isempty(rat)
    copyfile(fullfile(rat(1).folder, rat(1).name), cfg.dataDir);
end
clear cleanup

nNow = numel(dir(fullfile(cfg.dataDir, 'sub*_*.txt')));
nExp = cfg.nSubjects * numel(cfg.conds);
mwl_log('INFO', 'copied=%d files, now in %s: %d (expected %d)', ...
    numel(hit), cfg.dataDir, nNow, nExp);
if nNow ~= nExp
    mwl_log('WARN', 'file count differs from expected; run step2_load_STEW to see details');
end
mwl_log('INFO', 'PREPARE DATA DONE');
end
