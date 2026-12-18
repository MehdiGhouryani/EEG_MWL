function step9_ica1hz()
% Step 9 (control, run after step8):
% ICA is fitted on a copy high-passed at cfg.icaHighpassHz (default 1 Hz; ICLabel's
% documented input band starts at 1 Hz), then the unmixing is applied to the 0.5-45 Hz data.
% Eye ICs are removed the same way as in version B.
% Result = version C. Compared with A (eye kept) and B (eye ICs removed, original fit).
cfg = setup_project(true);
if ~isfield(cfg, 'icaHighpassHz')           % older mwl_config.m without this field
    cfg.icaHighpassHz = 1;
end
mwl_log('INIT', 'step9');
t0 = tic;

sumFile  = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
predFile = fullfile(cfg.resultsDir, sprintf('predictions_%s.mat', cfg.tag));
mwl_require_file(sumFile, 'step3_preprocess');
mwl_require_file(predFile, 'step5_classify');
S  = readtable(sumFile);
n  = height(S);
fi = find(ismember(cfg.chanNames, {'AF3', 'AF4'}));
nTot = numel(cfg.bandNames) * cfg.nChannels * cfg.nFeat;
hpTag = sprintf('%ghz', cfg.icaHighpassHz);
mwl_log('INFO', 'recordings=%d tag=%s icaHighpass=%gHz icaLowpass=45Hz', ...
    n, cfg.tag, cfg.icaHighpassHz);

% ---- preprocessing and features for version C
FC        = zeros(n, nTot);
nEyeC     = zeros(n, 1);
frontRedC = zeros(n, 1);
icAll     = zeros(0, 5);        % recording, IC number, P(Eye), frontal share, posterior share
for i = 1:n
    fname = char(string(S.FileName(i)));
    D = load(fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']), 'dataA');
    A = double(D.dataA);
    [Xc, nEyeC(i), icInfo] = ica1hz_clean(cfg, A);
    if ~isempty(icInfo)
        icAll = [icAll; i * ones(size(icInfo, 1), 1), icInfo]; %#ok<AGROW>
    end
    frontRedC(i) = 100 * (1 - mean(var(Xc(fi, :), 0, 2)) / mean(var(A(fi, :), 0, 2)));
    FC(i, :) = mwl_features(cfg, Xc);
    mwl_log('INFO', 'rec=%02d/%d file=%s eyeICs=%d frontRed=%.1f%%', ...
        i, n, fname, nEyeC(i), frontRedC(i));
end
meta = S;
meta.EyeICs_C   = nEyeC;
meta.FrontRed_C = frontRedC;
save(fullfile(cfg.resultsDir, sprintf('features_C_%s_%s.mat', hpTag, cfg.tag)), ...
    'FC', 'meta', '-v7.3');
mwl_log('INFO', 'C: eye ICs removed in %d of %d recordings (B: %d of %d)', ...
    sum(nEyeC > 0), n, sum(S.EyeICs > 0), n);
if ~isempty(icAll)
    T0 = array2table(icAll, 'VariableNames', {'Rec', 'IC', 'PEye', 'FrontShare', 'PostShare'});
    T0.Subject = S.Subject(icAll(:, 1));
    T0.Label   = S.Label(icAll(:, 1));
    writetable(T0, fullfile(cfg.resultsDir, sprintf('ic_removed_C_%s_%s.csv', hpTag, cfg.tag)));
    nCh = cfg.nChannels;
    mwl_log('INFO', ['removed ICs=%d | mean weight share frontal(AF3,AF4)=%.2f (uniform %.2f) ' ...
        'posterior(P7,P8,O1,O2)=%.2f (uniform %.2f) | ICs with frontal share >= 0.30: %d%%'], ...
        size(icAll, 1), mean(icAll(:, 4)), 2 / nCh, mean(icAll(:, 5)), 4 / nCh, ...
        round(100 * mean(icAll(:, 4) >= 0.30)));
end

% ---- classification with the same folds, models and feature sets as step5
P    = load(predFile);
y    = P.y;
subj = P.subj;
folds = mwl_make_folds(subj, cfg.nFold, cfg.nRep, cfg.seed);
nS = numel(cfg.bandNames) + 1;                    % five bands + all (top150 is skipped)
nM = numel(cfg.models);
perBand = cfg.nChannels * cfg.nFeat;
predC = nan(n, nS, nM, cfg.nRep);
rng(cfg.seed);
for r = 1:cfg.nRep
    for k = 1:cfg.nFold
        tr = folds(:, r) ~= k;
        te = ~tr;
        for s = 1:nS
            if s < nS
                cols = (s - 1) * perBand + (1:perBand);
            else
                cols = 1:nTot;
            end
            for m = 1:nM
                rng(cfg.seed + 10000*r + 1000*k + 100*s + m,'twister');
                predC(te, s, m, r) = mwl_train_predict(cfg.models{m}, ...
                    FC(tr, cols), y(tr), FC(te, cols));
            end
        end
    end
    mwl_log('INFO', 'version C rep=%d/%d elapsed=%.1fmin', r, cfg.nRep, toc(t0) / 60);
end

% ---- subject-level comparison (48 subjects; same sets and models for A, B and C)
setNames = [cfg.bandNames, {'all'}];
aA = mwl_subject_acc(P.predAll{1}, y, subj, 1:nS);
aB = mwl_subject_acc(P.predAll{2}, y, subj, 1:nS);
aC = mwl_subject_acc(predC, y, subj, 1:nS);
if any(~isfinite(predC(:)))
    mwl_log('WARN','C missing predictions=%d; inspect failed fits',nnz(~isfinite(predC)));
end
d  = aC - aA;
pO = signrank(aC, aA);
rng(cfg.seed);
bs = zeros(2000, 1);
for b = 1:2000
    bs(b) = mean(d(randi(numel(d), numel(d), 1)));
end
ci = prctile(bs, [2.5 97.5]);
mwl_log('INFO', ['overall (%d subjects, %d sets x %d models): A=%.1f B=%.1f C=%.1f | ' ...
    'C-A=%+.2f 95%%CI [%+.2f, %+.2f] p=%.4f | C-B=%+.2f'], ...
    numel(aA), nS, nM, mean(aA), mean(aB), mean(aC), mean(d), ci(1), ci(2), pO, ...
    mean(aC) - mean(aB));

Set = strings(nS + 1, 1);
Mean_A = zeros(nS + 1, 1);
Mean_B = zeros(nS + 1, 1);
Mean_C = zeros(nS + 1, 1);
p_CA   = nan(nS + 1, 1);
p_CB   = nan(nS + 1, 1);
for s = 1:nS
    a1 = mwl_subject_acc(P.predAll{1}, y, subj, s);
    a2 = mwl_subject_acc(P.predAll{2}, y, subj, s);
    a3 = mwl_subject_acc(predC, y, subj, s);
    Set(s)    = setNames{s};
    Mean_A(s) = mean(a1);
    Mean_B(s) = mean(a2);
    Mean_C(s) = mean(a3);
    p_CA(s)   = signrank(a3, a1);
    p_CB(s)   = signrank(a3, a2);
    mwl_log('INFO', 'set=%-5s A=%.1f B=%.1f C=%.1f | C-A=%+.1f (p=%.4f) C-B=%+.1f (p=%.4f)', ...
        setNames{s}, Mean_A(s), Mean_B(s), Mean_C(s), Mean_C(s) - Mean_A(s), p_CA(s), ...
        Mean_C(s) - Mean_B(s), p_CB(s));
end
Set(nS + 1)    = "overall";
Mean_A(nS + 1) = mean(aA);
Mean_B(nS + 1) = mean(aB);
Mean_C(nS + 1) = mean(aC);
p_CA(nS + 1)   = pO;
p_CB(nS + 1)   = signrank(aC, aB);

T = table(Set, Mean_A, Mean_B, Mean_C, Mean_C - Mean_A, Mean_C - Mean_B, p_CA, p_CB, ...
    'VariableNames', {'Set', 'MeanAcc_A', 'MeanAcc_B', 'MeanAcc_C', 'Diff_C_minus_A', ...
    'Diff_C_minus_B', 'P_C_vs_A', 'P_C_vs_B'});
writetable(T, fullfile(cfg.resultsDir, sprintf('control_ica%s_%s.csv', hpTag, cfg.tag)));
mwl_log('INFO', 'saved control_ica%s_%s.csv sec=%.1f', hpTag, cfg.tag, toc(t0));
mwl_log('INFO', 'STEP 9 DONE');
end

function [Xc, nEye, icInfo] = ica1hz_clean(cfg, A)
% Eye ICs fitted on a high-passed copy; the unmixing is applied to A (0.5-45 Hz data).
% icInfo rows: [IC, P(Eye), frontal share, posterior share]; share = sum|mixing weight| on group / total.
EEG = mwl_make_eeg(cfg, A);
Ecopy = mwl_filter_copy(cfg, EEG);
[M, Minv, pEye, nEye] = mwl_ica_fit(cfg, Ecopy);
rm = find(pEye >= cfg.eyeThresh);
Xc = A;
icInfo = zeros(0, 4);
if nEye > 0
    act = M * A;
    Xc  = A - Minv(:, rm) * act(rm, :);
    front = ismember(cfg.chanNames, {'AF3', 'AF4'});
    post  = ismember(cfg.chanNames, {'P7', 'P8', 'O1', 'O2'});
    icInfo = zeros(nEye, 4);
    for j = 1:nEye
        w = abs(Minv(:, rm(j)));
        icInfo(j, :) = [rm(j), pEye(rm(j)), sum(w(front)) / sum(w), sum(w(post)) / sum(w)];
    end
end
end
