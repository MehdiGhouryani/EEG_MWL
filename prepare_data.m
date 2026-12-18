function prepare_data(zipPath)
% Unzip the downloaded STEW zip and copy subXX_lo/hi.txt (+ ratings.txt) into data\STEW.
% Usage: prepare_data('C:\Users\you\Downloads\STEW Dataset.zip')
cfg = setup_project(false);
if ~strcmp(cfg.dataset,'STEW')
    error('prepare_data:dataset','prepare_data requires STEW mode.');
end
mwl_log('INIT', 'prep');
if nargin == 0
    zipDir = fullfile(cfg.root,'data','STEW');
    archives = dir(fullfile(zipDir,'*.zip'));
    archives = archives(~[archives.isdir]);
    if numel(archives) ~= 1
        error('prepare_data:zip','Place one STEW ZIP in %s or call prepare_data(zipPath).',zipDir);
    end
    zipPath = fullfile(archives.folder,archives.name);
elseif ~isfile(zipPath)
    error('prepare_data:zip','ZIP not found: %s',zipPath);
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

% Reject incomplete or ambiguous archives before copying.
names = strings(cfg.nSubjects,numel(cfg.conds));
for s = 1:cfg.nSubjects
    for c = 1:numel(cfg.conds)
        names(s,c) = sprintf('sub%02d_%s.txt',s,cfg.conds{c});
    end
end
files = strings(size(names));
for k = 1:numel(names)
    match = hit(strcmp({hit.name},names(k)));
    if numel(match) ~= 1
        error('prepare_data:inventory','Expected one %s, found %d. No files copied.',names(k),numel(match));
    end
    files(k) = fullfile(match.folder,match.name);
    X = readmatrix(files(k));
    if ~isequal(size(X),[cfg.nSamples cfg.nChannels]) || any(~isfinite(X(:)))
        error('prepare_data:invalid','Invalid %s. No files copied.',names(k));
    end
end
if ~isfolder(cfg.dataDir), mkdir(cfg.dataDir); end
for k = 1:numel(names)
    copyfile(files(k),fullfile(cfg.dataDir,names(k)));
end
rat = dir(fullfile(tmp,'**','ratings.txt'));
if isscalar(rat)
    copyfile(fullfile(rat.folder,rat.name),cfg.dataDir);
end
mwl_log('INFO','prepared=%d folder=%s',numel(names),cfg.dataDir);
end
