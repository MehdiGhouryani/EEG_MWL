function step7_controls()
% Step 7 (controls, run after step6):
%   control 1: version B must equal version A where no Eye IC was removed (code-path check).
%   control 2: can blink-related features alone predict the label? (artifact-label confound)
cfg = setup_project(false);
mwl_log('INIT', 'step7');
t0 = tic;

sumFile = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
mwl_require_file(sumFile, 'step3_preprocess');
S  = readtable(sumFile);
n  = height(S);
fi = find(ismember(cfg.chanNames, {'AF3', 'AF4'}));

blinkRate = zeros(n, 1);
relDiff   = zeros(n, 1);
for i = 1:n
    fname = char(string(S.FileName(i)));
    D = load(fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']), 'dataA', 'dataB');
    A = double(D.dataA);
    B = double(D.dataB);
    minutes      = size(A, 2) / cfg.fs / 60;
    blinkRate(i) = count_blinks(mean(A(fi, :), 1), cfg.fs) / minutes;
    relDiff(i)   = norm(A(:) - B(:)) / norm(A(:));
end

% control 1: code path
noEye = S.EyeICs == 0;
if sum(noEye) == 0
    mwl_log('INFO', 'control1 skipped: every recording has at least one Eye IC');
elseif any(~isfinite(relDiff(noEye)) | relDiff(noEye) > 1e-6)
    mwl_log('ERROR', 'control1 FAILED: version B changed data where no Eye IC was removed');
    error('step7:control','Unexpected A/B difference. Check the preprocessing cache.');
else
    mwl_log('INFO', 'control1 PASSED: version B equals version A where no Eye IC was removed (%d recordings)', ...
        sum(noEye));
end
if any(~noEye)
    mwl_log('INFO', 'recordings with Eye IC removed=%d | relative A-B change: median=%.4f', ...
        sum(~noEye), median(relDiff(~noEye)));
end

% control 2: can blink-related features alone predict the label?
y    = double(S.Label);
subj = S.Subject;
X    = [blinkRate, double(S.FrontalRed_pct)];
mwl_log('INFO', 'blink rate per min: lo=%.2f hi=%.2f', ...
    mean(blinkRate(y == 0)), mean(blinkRate(y == 1)));
mwl_log('INFO', 'single feature blink rate: AUC=%.3f (0.5 = chance)', auc_of(blinkRate, y));

folds = mwl_make_folds(subj, cfg.nFold, cfg.nRep, cfg.seed);
accR  = zeros(cfg.nRep, 1);
aucR  = zeros(cfg.nRep, 1);
for r = 1:cfg.nRep
    yh = zeros(n, 1);
    sc = zeros(n, 1);
    for k = 1:cfg.nFold
        tr = folds(:, r) ~= k;
        te = ~tr;
        mdl = fitcdiscr(X(tr, :), y(tr));
        [lab, s] = predict(mdl, X(te, :));
        yh(te) = lab;
        sc(te) = s(:, 2);
    end
    accR(r) = mean(yh == y);
    aucR(r) = auc_of(sc, y);
end
mwl_log('INFO', 'artifact-only model (blink rate + frontal variance share): acc=%.1f%% sd=%.1f AUC=%.3f', ...
    100 * mean(accR), 100 * std(accR), mean(aucR));
if mean(aucR) > 0.65
    mwl_log('WARN', ['artifact features predict the label (AUC > 0.65): the eye-removal ' ...
        'comparison may reflect label-correlated artifacts']);
else
    mwl_log('INFO', 'artifact features are weak predictors of the label (AUC <= 0.65)');
end

R = table(S.Subject, S.Label, S.FileName, blinkRate, double(S.FrontalRed_pct), S.EyeICs, relDiff, ...
    'VariableNames', {'Subject', 'Label', 'FileName', 'BlinkPerMin', 'FrontalRedPct', 'EyeICs', 'RelChangeAB'});
writetable(R, fullfile(cfg.resultsDir, sprintf('control_artifacts_%s.csv', cfg.tag)));
mwl_log('INFO', 'saved control_artifacts_%s.csv sec=%.1f', cfg.tag, toc(t0));
mwl_log('INFO', 'STEP 7 DONE');
end

function nB = count_blinks(x, fs)
% Count blink-like deflections of either polarity: amplitude above 4 robust SD.
x   = double(x) - median(double(x));
thr = 4 * 1.4826 * median(abs(x));
d   = round(0.4 * fs);
p1  = findpeaks(x,  'MinPeakHeight', thr, 'MinPeakDistance', d);
p2  = findpeaks(-x, 'MinPeakHeight', thr, 'MinPeakDistance', d);
nB  = numel(p1) + numel(p2);
end

function a = auc_of(score, y)
% Area under the ROC curve for the positive class (1).
[~, ~, ~, a] = perfcurve(y, score, 1);
end
