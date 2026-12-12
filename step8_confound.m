function step8_confound()
% Step 8 (confound analyses, run after step7; uses existing outputs only):
%   A) subject level: does the B-A accuracy gap follow each subject's blink-rate change?
%   B) channel subsets: A vs B accuracy with posterior channels only and frontal channels only.
cfg = setup_project(false);
mwl_log('INIT', 'step8');
t0 = tic;
versions = {'A', 'B'};

ctrlFile = fullfile(cfg.resultsDir, sprintf('control_artifacts_%s.csv', cfg.tag));
predFile = fullfile(cfg.resultsDir, sprintf('predictions_%s.mat', cfg.tag));
featFile = fullfile(cfg.resultsDir, sprintf('features_%s.mat', cfg.tag));
mwl_require_file(ctrlFile, 'step7_controls');
mwl_require_file(predFile, 'step5_classify');
mwl_require_file(featFile, 'step4_features');

% ---- A) subject-level association between blink change and the B-A gap
C = readtable(ctrlFile);
P = load(predFile);
subjList = unique(P.subj);
nSub = numel(subjList);

accSub = zeros(nSub, 2);
for v = 1:2
    pr = P.predAll{v};                          % n x sets x models x reps
    ok = double(pr == P.y);
    ok(isnan(pr)) = NaN;
    ok = mean(ok, 4, 'omitnan');                % n x sets x models
    for k = 1:nSub
        okS = ok(P.subj == subjList(k), :, :);
        accSub(k, v) = 100 * mean(okS(:), 'omitnan');
    end
end
gap = accSub(:, 2) - accSub(:, 1);              % B - A; negative = eye removal hurts

dBlink = zeros(nSub, 1);
for k = 1:nSub
    rows = C.Subject == subjList(k);
    dBlink(k) = mean(C.BlinkPerMin(rows & C.Label == 1)) - ...
                mean(C.BlinkPerMin(rows & C.Label == 0));
end
[rho, pRho] = corr(dBlink, gap, 'Type', 'Spearman');
mwl_log('INFO', ['A) subjects=%d rho(blink change hi-lo, gap B-A)=%.3f p=%.4f ' ...
    '(negative rho: larger blink increase goes with larger loss after eye removal)'], ...
    nSub, rho, pRho);

Ts = table(subjList, accSub(:, 1), accSub(:, 2), gap, dBlink, ...
    'VariableNames', {'Subject', 'AccA', 'AccB', 'GapBminusA', 'BlinkChangeHiMinusLo'});
writetable(Ts, fullfile(cfg.resultsDir, sprintf('confound_subjects_%s.csv', cfg.tag)));

% ---- B) posterior-only and frontal-only feature subsets
L    = load(featFile);
y    = double(L.meta.Label);
subj = L.meta.Subject;
folds  = mwl_make_folds(subj, cfg.nFold, cfg.nRep, cfg.seed);
subsets = struct('name', {'posterior', 'frontal'}, ...
    'chans', {{'P7', 'P8', 'O1', 'O2'}, {'AF3', 'AF4', 'F3', 'F4', 'F7', 'F8'}});
models = {'LDA', 'SVM'};

nRows      = numel(subsets) * numel(versions) * numel(models);
SubsetName = strings(nRows, 1);
Version    = strings(nRows, 1);
Model      = strings(nRows, 1);
MeanAcc    = nan(nRows, 1);
SdAcc      = nan(nRows, 1);
row = 0;
for s = 1:numel(subsets)
    cols = channel_cols(cfg, subsets(s).chans);
    for v = 1:numel(versions)
        if v == 1
            F = L.FA;
        else
            F = L.FB;
        end
        X = F(:, cols);
        for m = 1:numel(models)
            row  = row + 1;
            accR = nan(cfg.nRep, 1);
            for r = 1:cfg.nRep
                yh = nan(numel(y), 1);
                for k = 1:cfg.nFold
                    tr = folds(:, r) ~= k;
                    te = ~tr;
                    yh(te) = mwl_train_predict(models{m}, X(tr, :), y(tr), X(te, :));
                end
                if ~any(isnan(yh))
                    accR(r) = 100 * mean(yh == y);
                end
            end
            SubsetName(row) = subsets(s).name;
            Version(row)    = versions{v};
            Model(row)      = models{m};
            MeanAcc(row)    = mean(accR, 'omitnan');
            SdAcc(row)      = std(accR, 'omitnan');
            if any(isnan(accR))
                mwl_log('WARN', 'subset=%s version=%s model=%s: %d repeat(s) failed', ...
                    subsets(s).name, versions{v}, models{m}, sum(isnan(accR)));
            end
        end
    end
end

T = table(SubsetName, Version, Model, MeanAcc, SdAcc);
writetable(T, fullfile(cfg.resultsDir, sprintf('confound_subsets_%s.csv', cfg.tag)));
for s = 1:numel(subsets)
    for m = 1:numel(models)
        iA = find(SubsetName == subsets(s).name & Version == "A" & Model == models{m});
        iB = find(SubsetName == subsets(s).name & Version == "B" & Model == models{m});
        mwl_log('INFO', 'B) %-9s %-4s A=%.1f B=%.1f gap(B-A)=%+.1f', ...
            subsets(s).name, models{m}, MeanAcc(iA), MeanAcc(iB), MeanAcc(iB) - MeanAcc(iA));
    end
end

mwl_log('INFO', 'saved confound_subsets and confound_subjects for %s sec=%.1f', ...
    cfg.tag, toc(t0));
mwl_log('INFO', 'STEP 8 DONE');
end

function cols = channel_cols(cfg, chans)
% Column indices of the given channels in every band (band-major layout of step4).
ci = find(ismember(cfg.chanNames, chans));
perBand = cfg.nChannels * cfg.nFeat;
cols = [];
for b = 1:numel(cfg.bandNames)
    for c = ci
        cols = [cols, (b - 1) * perBand + (c - 1) * cfg.nFeat + (1:cfg.nFeat)]; %#ok<AGROW>
    end
end
end
