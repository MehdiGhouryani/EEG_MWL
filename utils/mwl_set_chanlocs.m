function EEG = mwl_set_chanlocs(EEG, chanNames)
% Assign 10-5 electrode positions (needed by ICLabel) from the EEGLAB DIPFIT file.
persistent locFile
if isempty(locFile)
    root = fileparts(which('eeglab'));
    hit  = dir(fullfile(root, '**', 'standard-10-5-cap385.elp'));
    if isempty(hit)
        error('mwl_set_chanlocs:noFile', ...
            'standard-10-5-cap385.elp not found. Install the DIPFIT plugin.');
    end
    locFile = fullfile(hit(1).folder, hit(1).name);
end
EEG.chanlocs = struct('labels', chanNames);
EEG = mwl_quiet(@pop_chanedit, EEG, 'lookup', locFile);
end
