function step3_preprocess()
% Step 3: build version A (eye artifacts kept) and version B (eye ICs removed).
% Each recording is cached in results/preproc_<tag>/; finished files are skipped on re-run.
cfg = setup_project(true);
mwl_log('INIT', 'step3');
mwl_log('INFO', 'tag=%s useASR=%d filter=%.1f-%.0fHz nIC=%d eyeThresh=%.2f seed=%d', ...
    cfg.tag, cfg.useASR, cfg.filterHz(1), cfg.filterHz(2), cfg.nIC, ...
    cfg.eyeThresh, cfg.seed);

mwl_require_file(fullfile(cfg.resultsDir, 'metadata_STEW.csv'), 'step2_load_STEW');
M = readtable(fullfile(cfg.resultsDir, 'metadata_STEW.csv'));
M = M(ismember(string(M.Status), ["ok", "warn"]), :);
n = height(M);
mwl_log('INFO', 'recordings=%d cache=%s', n, cfg.cacheDir);

infoAll = cell(n, 1);
nFail   = 0;
nNew    = 0;
nCached = 0;
tStart  = tic;

for i = 1:n
    fname     = char(string(M.FileName(i)));
    cacheFile = fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']);

    if isfile(cacheFile)
        try
            % Validate the complete cache contract without loading the large EEG matrices.
            vars = whos('-file', cacheFile);
            names = {vars.name};
            required = {'dataA', 'dataB', 'info'};
            if ~all(ismember(required, names))
                error('incomplete cache: expected dataA, dataB and info');
            end
            a = vars(strcmp(names, 'dataA'));
            b = vars(strcmp(names, 'dataB'));
            if numel(a.size) ~= 2 || numel(b.size) ~= 2 || ...
                    a.size(1) ~= cfg.nChannels || ~isequal(a.size, b.size)
                error('invalid cached data dimensions');
            end
            S = load(cacheFile, 'info');
            if ~isfield(S.info, 'frontalRedPct') || ~isfield(S.info, 'samples') || ...
                    S.info.samples ~= a.size(2)
                error('outdated or inconsistent cache metadata');
            end
            infoAll{i} = S.info;
            nCached = nCached + 1;
            continue
        catch ME
            mwl_log('WARN', 'file=%s cache unreadable/outdated (%s), reprocessing', ...
                fname, ME.message);
        end
    end

    t1 = tic;
    try
        X     = readmatrix(fullfile(cfg.dataDir, fname));
        out   = mwl_preprocess(cfg, X, fname);
        dataA = out.A;
        dataB = out.B;
        info  = rmfield(out, {'A', 'B'});
        infoAll{i} = info;
        save(cacheFile, 'dataA', 'dataB', 'info', '-v7');
        nNew = nNew + 1;
        etaMin = toc(tStart) / nNew * (n - i) / 60;
        mwl_log('INFO', ['rec=%02d/%d file=%s status=done eyeICs=%d maxPeye=%.2f ' ...
            'frontRed=%.1f%% asr=%.1f%% sec=%.1f eta=%.1fmin'], i, n, fname, ...
            info.nEye, info.maxEyeProb, info.frontalRedPct, info.asrPct, toc(t1), etaMin);
    catch ME
        nFail = nFail + 1;
        mwl_log('ERROR', 'rec=%02d/%d file=%s status=failed where=%s msg=%s', ...
            i, n, fname, mwl_err_where(ME), ME.message);
        if nFail >= 3 && nNew == 0
            error('step3:systematic', ...
                'First %d recordings all failed; stopping early. See the log.', nFail);
        end
    end
end

% summary table (successful recordings only)
okIdx = find(~cellfun(@isempty, infoAll));
Subject  = M.Subject(okIdx);
Condition = string(M.Condition(okIdx));
Label    = M.Label(okIdx);
FileName = string(M.FileName(okIdx));
Samples  = cellfun(@(s) s.samples,    infoAll(okIdx));
ASR_pct  = cellfun(@(s) s.asrPct,     infoAll(okIdx));
EyeICs   = cellfun(@(s) s.nEye,       infoAll(okIdx));
MaxPeye  = cellfun(@(s) s.maxEyeProb, infoAll(okIdx));
FrontalRed_pct = cellfun(@(s) s.frontalRedPct, infoAll(okIdx));
Summary  = table(Subject, Condition, Label, FileName, Samples, ASR_pct, EyeICs, MaxPeye, ...
                 FrontalRed_pct);
writetable(Summary, fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag)));

mwl_log('INFO', 'summary ok=%d new=%d cached=%d failed=%d sec=%.1f', ...
    numel(okIdx), nNew, nCached, nFail, toc(tStart));
mwl_log('INFO', 'eyeICs mean lo=%.2f hi=%.2f | recordings with eyeICs=%d of %d', ...
    mean(EyeICs(Label == 0)), mean(EyeICs(Label == 1)), sum(EyeICs > 0), numel(EyeICs));
mwl_log('INFO', 'frontal variance removed by B: mean=%.1f%% | recordings with eyeICs>0: %.1f%%', ...
    mean(FrontalRed_pct), mean(FrontalRed_pct(EyeICs > 0)));
if nFail > 0
    error('step3:failed', '%d recording(s) failed. Fix the cause and re-run (cache is kept).', nFail);
end
mwl_log('INFO', 'STEP 3 DONE');
end
