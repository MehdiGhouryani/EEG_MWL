function step4_features()
% Step 4: DWT band statistics + PSD for every recording, versions A and B.
% 5 bands x 14 channels x 11 features = 770 features per recording.
cfg = setup_project(false);
mwl_log('INIT', 'step4');
t0 = tic;

summaryFile = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
mwl_require_file(summaryFile, 'step3_preprocess');
meta = readtable(summaryFile);
n    = height(meta);
nTot = numel(cfg.bandNames) * cfg.nChannels * cfg.nFeat;
mwl_log('INFO', 'tag=%s recordings=%d features=%d', cfg.tag, n, nTot);

FA = zeros(n, nTot);
FB = zeros(n, nTot);
for i = 1:n
    fname = char(string(meta.FileName(i)));
    S = load(fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']), 'dataA', 'dataB');
    FA(i, :) = mwl_features(cfg, S.dataA);
    FB(i, :) = mwl_features(cfg, S.dataB);
    if mod(i, 8) == 0 || i == n
        mwl_log('INFO', 'rec=%02d/%d elapsed=%.1fmin eta=%.1fmin', i, n, ...
            toc(t0) / 60, toc(t0) / i * (n - i) / 60);
    end
end

featNames = mwl_feature_names(cfg);
for v = {'A', 'B'}
    F = FA;
    if strcmp(v{1}, 'B')
        F = FB;
    end
    bad = ~isfinite(F);
    if any(bad(:))
        cols = find(any(bad, 1));
        mwl_log('ERROR', 'version=%s non-finite values in %d column(s), first: %s', ...
            v{1}, numel(cols), strjoin(cellstr(featNames(cols(1:min(3, end)))), ', '));
        error('step4:nonFinite', 'Non-finite features found. See the log.');
    end
end

save(fullfile(cfg.resultsDir, sprintf('features_%s.mat', cfg.tag)), ...
    'FA', 'FB', 'meta', 'featNames', '-v7.3');
mwl_log('INFO', 'saved features_%s.mat size=%dx%d sec=%.1f', ...
    cfg.tag, n, nTot, toc(t0));
mwl_log('INFO', 'STEP 4 DONE');
end
