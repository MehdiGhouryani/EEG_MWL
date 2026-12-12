function cfg = setup_project(needEEGLAB)
% Add project paths, create output folders, optionally start EEGLAB (no GUI).
if nargin < 1
    needEEGLAB = false;
end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'utils'));
cfg = mwl_config();

for d = {cfg.resultsDir, cfg.logDir, cfg.figDir, cfg.cacheDir}
    if ~isfolder(d{1})
        mkdir(d{1});
    end
end

if needEEGLAB && isempty(which('pop_iclabel'))
    if isempty(which('eeglab'))
        hit = dir(fullfile(cfg.eeglabDir, '**', 'eeglab.m'));
        if isempty(hit)
            error('setup_project:noEEGLAB', ...
                'eeglab.m not found. Put EEGLAB in %s or add it to the path.', ...
                cfg.eeglabDir);
        end
        [~, ix] = min(cellfun(@numel, {hit.folder}));   % shallowest eeglab.m
        addpath(hit(ix).folder);
    end
    mwl_quiet(@eeglab, 'nogui');
end
end
