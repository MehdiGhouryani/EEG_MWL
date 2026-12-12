function Ecopy = mwl_filter_copy(cfg, EEG)
% Band-pass copy from cfg.icaHighpassHz to 45 Hz, used only to fit ICA.
try
    Ecopy = mwl_quiet(@pop_eegfiltnew, EEG, 'locutoff', cfg.icaHighpassHz, 'hicutoff', 45);
catch
    Ecopy = mwl_quiet(@pop_eegfiltnew, EEG, cfg.icaHighpassHz, 45);
end
end
