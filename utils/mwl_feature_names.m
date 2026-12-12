function names = mwl_feature_names(cfg)
% Column names in the same order as mwl_features (band, channel, feature).
nB = numel(cfg.bandNames);
nC = cfg.nChannels;
nF = cfg.nFeat;
names = strings(1, nB * nC * nF);
k = 0;
for b = 1:nB
    for c = 1:nC
        for f = 1:nF
            k = k + 1;
            names(k) = sprintf('%s_%s_%s', cfg.bandNames{b}, ...
                cfg.chanNames{c}, cfg.featNames{f});
        end
    end
end
end
