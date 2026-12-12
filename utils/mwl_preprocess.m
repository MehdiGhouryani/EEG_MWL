function out = mwl_preprocess(cfg, X, name)
% Version A: DC removal, FIR band-pass, common average reference (+ ASR if enabled).
% Version B: version A, then ICA and removal of ICLabel "Eye" components.
% X: samples x channels. Returns single data (channels x samples) and info.

EEG = eeg_emptyset;
EEG.setname = name;
EEG.data    = double(X.');
EEG.data    = EEG.data - mean(EEG.data, 2);      % remove DC offset
EEG.nbchan  = size(EEG.data, 1);
EEG.pnts    = size(EEG.data, 2);
EEG.trials  = 1;
EEG.srate   = cfg.fs;
EEG.xmin    = 0;
EEG.xmax    = (EEG.pnts - 1) / cfg.fs;
EEG = mwl_set_chanlocs(EEG, cfg.chanNames);

try
    EEG = mwl_quiet(@pop_eegfiltnew, EEG, ...
        'locutoff', cfg.filterHz(1), 'hicutoff', cfg.filterHz(2));
catch
    EEG = mwl_quiet(@pop_eegfiltnew, EEG, cfg.filterHz(1), cfg.filterHz(2));  % older EEGLAB
end
EEG = mwl_quiet(@pop_reref, EEG, []);

out.asrPct = 0;
if cfg.useASR
    n0  = EEG.pnts;
    EEG = mwl_quiet(@pop_clean_rawdata, EEG, ...
        'FlatlineCriterion', 'off', 'ChannelCriterion', 'off', ...
        'LineNoiseCriterion', 'off', 'Highpass', 'off', ...
        'BurstCriterion', cfg.asrBurst, 'WindowCriterion', 'off', ...
        'BurstRejection', 'on', 'Distance', 'Euclidian');
    out.asrPct = 100 * (1 - EEG.pnts / n0);
end
out.A = single(EEG.data);

% version B
rng(cfg.seed);
EEGb = mwl_quiet(@pop_runica, EEG, ...
    'icatype', 'runica', 'extended', 1, 'pca', cfg.nIC);
EEGb = mwl_quiet(@pop_iclabel, EEGb, 'default');
cls  = EEGb.etc.ic_classification.ICLabel.classes;
P    = EEGb.etc.ic_classification.ICLabel.classifications;
pEye = P(:, strcmpi(cls, 'Eye'));
rm   = find(pEye >= cfg.eyeThresh);
if ~isempty(rm)
    EEGb = mwl_quiet(@pop_subcomp, EEGb, rm, 0);
end
out.B          = single(EEGb.data);
out.nEye       = numel(rm);
out.maxEyeProb = max(pEye);
out.samples    = size(out.A, 2);

% variance removed on AF3/AF4 by version B (independent check of eye removal)
fi = find(ismember(cfg.chanNames, {'AF3', 'AF4'}));
vA = mean(var(double(out.A(fi, :)), 0, 2));
vB = mean(var(double(out.B(fi, :)), 0, 2));
out.frontalRedPct = 100 * (1 - vB / vA);
end
