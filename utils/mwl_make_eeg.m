function EEG = mwl_make_eeg(cfg, A)
% EEGLAB structure for a channels x samples matrix, with electrode positions (needed by ICLabel).
EEG = eeg_emptyset;
EEG.data   = A;
EEG.nbchan = size(A, 1);
EEG.pnts   = size(A, 2);
EEG.trials = 1;
EEG.srate  = cfg.fs;
EEG.xmin   = 0;
EEG.xmax   = (EEG.pnts - 1) / cfg.fs;
EEG = mwl_set_chanlocs(EEG, cfg.chanNames);
end
