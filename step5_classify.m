function step5_classify()
% Step 5: classify low vs high MWL for versions A and B.
% Subject-wise k-fold CV (both recordings of a subject stay in one fold), repeated nRep
% times. Folds are shared by A and B, so the comparison is paired.
cfg = setup_project(false);
mwl_log('INIT', 'step5');
t0 = tic;

featFile = fullfile(cfg.resultsDir, sprintf('features_%s.mat', cfg.tag));
mwl_require_file(featFile, 'step4_features');
L    = load(featFile);
y    = double(L.meta.Label);
subj = L.meta.Subject;
n    = numel(y);

nB      = numel(cfg.bandNames);
perBand = cfg.nChannels * cfg.nFeat;
setNames = [cfg.bandNames, {'all', sprintf('top%d', cfg.topK)}];
nS = numel(setNames);
nM = numel(cfg.models);
vers = {'A', 'B'};
Fs   = {L.FA, L.FB};

folds = mwl_make_folds(subj, cfg.nFold, cfg.nRep, cfg.seed);
rng(cfg.seed);                       % model randomness independent of fold generation
mwl_log('INFO', 'tag=%s samples=%d subjects=%d features=%d', ...
    cfg.tag, n, numel(unique(subj)), size(L.FA, 2));
mwl_log('INFO', 'folds=%d reps=%d sets=%d models=%d topK=%d', ...
    cfg.nFold, cfg.nRep, nS, nM, cfg.topK);

nRows = numel(vers) * nS * nM;
Ver   = strings(nRows, 1);  Set  = strings(nRows, 1);  Model = strings(nRows, 1);
Acc   = nan(nRows, 1);      AccSd = nan(nRows, 1);
Prec  = nan(nRows, 1);      Rec = nan(nRows, 1);       F1 = nan(nRows, 1);
NValid = zeros(nRows, 1);

row = 0;
predAll = cell(1, numel(vers));
for v = 1:numel(vers)
    F    = Fs{v};
    yhat = nan(n, nS, nM, cfg.nRep);
    for r = 1:cfg.nRep
        for k = 1:cfg.nFold
            tr = folds(:, r) ~= k;
            te = ~tr;
            rankIdx = rank_by_auc(F(tr, :), y(tr));
            for s = 1:nS
                if s <= nB
                    cols = (s - 1) * perBand + (1:perBand);
                elseif s == nB + 1
                    cols = 1:size(F, 2);
                else
                    cols = rankIdx(1:cfg.topK);
                end
                for m = 1:nM
                    % Same seed for corresponding A/B fits; splits and model randomness are paired.
                    rng(cfg.seed + 10000*r + 1000*k + 100*s + m,'twister');
                    yhat(te, s, m, r) = mwl_train_predict(cfg.models{m}, ...
                        F(tr, cols), y(tr), F(te, cols));
                end
            end
            if r == 1 && v == 1
                mwl_log('INFO', 'version=A rep=1 fold=%d/%d elapsed=%.1fmin estimate_total=%.0fmin', ...
                    k, cfg.nFold, toc(t0) / 60, toc(t0) / 60 / k * cfg.nFold * cfg.nRep * numel(vers));
            end
        end
        mwl_log('INFO', 'version=%s rep=%d/%d elapsed=%.1fmin', ...
            vers{v}, r, cfg.nRep, toc(t0) / 60);
    end

    predAll{v} = yhat;
    for s = 1:nS
        for m = 1:nM
            row = row + 1;
            M = nan(cfg.nRep, 4);
            for r = 1:cfg.nRep
                yh = yhat(:, s, m, r);
                if ~any(isnan(yh))
                    M(r, :) = calc_metrics(y, yh);
                end
            end
            Ver(row) = vers{v};  Set(row) = setNames{s};  Model(row) = cfg.models{m};
            NValid(row) = sum(~isnan(M(:, 1)));
            Acc(row)    = 100 * mean(M(:, 1), 'omitnan');
            AccSd(row)  = 100 * std(M(:, 1), 'omitnan');
            Prec(row)   = 100 * mean(M(:, 2), 'omitnan');
            Rec(row)    = 100 * mean(M(:, 3), 'omitnan');
            F1(row)     = 100 * mean(M(:, 4), 'omitnan');
        end
    end
    sel = Ver == vers{v};
    idx = find(sel);
    validLocal = find(isfinite(Acc(sel)));
    if isempty(validLocal)
        error('step5:noValidModel','All classifier configurations failed for version %s.',vers{v});
    end
    [bestAcc, bestLocal] = max(Acc(idx(validLocal)));
    iBest = idx(validLocal(bestLocal));
    mwl_log('INFO', 'version=%s best set=%s model=%s acc=%.1f | mean acc over all configs=%.1f', ...
        vers{v}, Set(iBest), Model(iBest), bestAcc, mean(Acc(sel), 'omitnan'));
end

T = table(Ver, Set, Model, Acc, AccSd, Prec, Rec, F1, NValid);
writetable(T, fullfile(cfg.resultsDir, sprintf('results_all_%s.csv', cfg.tag)));
modelNames = cfg.models;
save(fullfile(cfg.resultsDir, sprintf('predictions_%s.mat', cfg.tag)), ...
    'predAll', 'y', 'subj', 'setNames', 'modelNames', '-v7');
nPartial = sum(NValid < cfg.nRep);
if nPartial > 0
    mwl_log('WARN', 'configs with failed repeats=%d (see WARN lines above)', nPartial);
end
mwl_log('INFO', 'saved results_all_%s.csv rows=%d sec=%.1f', cfg.tag, nRows, toc(t0));
mwl_log('INFO', 'STEP 5 DONE');
end

function idx = rank_by_auc(X, y)
% Rank features by |AUC - 0.5| using training rows only.
R = zeros(size(X));
for j = 1:size(X, 2)
    R(:, j) = tiedrank(X(:, j));
end
n1  = sum(y == 1);
n0  = sum(y == 0);
auc = (sum(R(y == 1, :), 1) - n1 * (n1 + 1) / 2) / (n1 * n0);
[~, idx] = sort(abs(auc - 0.5), 'descend');
end

function m = calc_metrics(y, yh)
% [accuracy precision recall F1]; positive class = 1 (high MWL).
TP = sum(yh == 1 & y == 1);
TN = sum(yh == 0 & y == 0);
FP = sum(yh == 1 & y == 0);
FN = sum(yh == 0 & y == 1);
acc  = (TP + TN) / numel(y);
prec = TP / max(TP + FP, 1);
rec  = TP / max(TP + FN, 1);
f1   = 2 * prec * rec / max(prec + rec, eps);
m = [acc prec rec f1];
end
