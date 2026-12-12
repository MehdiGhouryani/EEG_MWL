function step11_blinkfree()
% Step 11 (confound test, run after step5):
% Removes +/-0.4 s around every blink-like peak of the frontal signal (the same samples
% in A and B), recomputes features and repeats the A vs B comparison on the remaining data.
% If the B-A gap shrinks to zero, the gap depends on blink-related data. If it persists,
% it does not come from blink windows.
cfg = setup_project(false);
if ~isfield(cfg, 'icaHighpassHz')
    cfg.icaHighpassHz = 1;
end
mwl_log('INIT', 'step11');
t0 = tic;
versions = {'A', 'B'};
minKeep  = 0.6;                       % recordings keeping less than 60% of samples are dropped

sumFile  = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
predFile = fullfile(cfg.resultsDir, sprintf('predictions_%s.mat', cfg.tag));
mwl_require_file(sumFile, 'step3_preprocess');
mwl_require_file(predFile, 'step5_classify');
S  = readtable(sumFile);
P  = load(predFile);
n  = height(S);
fi = find(ismember(cfg.chanNames, {'AF3', 'AF4'}));
nB = numel(cfg.bandNames);
nTot    = nB * cfg.nChannels * cfg.nFeat;
perBand = cfg.nChannels * cfg.nFeat;
FA = zeros(n, nTot);
FB = zeros(n, nTot);
keepFrac = zeros(n, 1);
nBlinks  = zeros(n, 1);
nSegUsed = zeros(n, 1);
valid    = false(n, 1);
minSegmentSec = 4; % do not concatenate separated clean segments across removed blink intervals

% ---- blink-free features for A and B (same mask; summarize contiguous segments separately)
for i = 1:n
    fname = char(string(S.FileName(i)));
    D = load(fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']), 'dataA', 'dataB');
    A = double(D.dataA);
    B = double(D.dataB);
    [bad, nBlinks(i)] = blink_mask(mean(A(fi, :), 1), cfg.fs);
    keep = ~bad;
    keepFrac(i) = mean(keep);
    if keepFrac(i) < minKeep
        continue
    end
    try
        [FA(i,:),nSegA] = features_on_kept_segments(cfg,A,keep,minSegmentSec);
        [FB(i,:),nSegB] = features_on_kept_segments(cfg,B,keep,minSegmentSec);
        if nSegA ~= nSegB
            error('A/B feature extraction used different clean segments.');
        end
        nSegUsed(i) = nSegA;
        valid(i) = true;
    catch ME
        mwl_log('WARN','blink-free feature extraction failed for %s: %s',fname,ME.message);
    end
end

maskSummary = table(S.Subject,S.Label,string(S.FileName),nBlinks,keepFrac,nSegUsed,valid, ...
    'VariableNames',{'Subject','Label','FileName','BlinkCount','KeepFraction','SegmentsUsed','Valid'});
writetable(maskSummary,fullfile(cfg.resultsDir,sprintf('blinkfree_mask_summary_%s.csv',cfg.tag)));
subjAll = double(S.Subject);
u = unique(subjAll);
subjOK = false(numel(u), 1);
for k = 1:numel(u)
    subjOK(k) = all(valid(subjAll == u(k)));
end
keepRec = valid & ismember(subjAll, u(subjOK));
mwl_log('INFO', ['blink-free data: blinks per recording median=%.0f | keep fraction median=%.2f ' ...
    'min=%.2f | recordings valid=%d | subjects with both recordings valid=%d of %d'], ...
    median(nBlinks), median(keepFrac), min(keepFrac), sum(valid), sum(subjOK), numel(u));
if sum(subjOK) < numel(u)
    mwl_log('WARN', '%d subject(s) dropped because one recording lost too many samples', ...
        numel(u) - sum(subjOK));
end

FA   = FA(keepRec, :);
FB   = FB(keepRec, :);
y    = double(S.Label(keepRec));
subj = subjAll(keepRec);

% ---- classification with the same folds, models and feature sets as step5 (no top150)
folds = mwl_make_folds(subj, cfg.nFold, cfg.nRep, cfg.seed);
nS = nB + 1;
nM = numel(cfg.models);
nv = numel(y);
predBF = cell(1, 2);
rng(cfg.seed);
for v = 1:2
    if v == 1
        F = FA;
    else
        F = FB;
    end
    pr = nan(nv, nS, nM, cfg.nRep);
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
                    % Pair stochastic model fits across A/B on the same split.
                    rng(cfg.seed + 10000*r + 1000*k + 100*s + m,'twister');
                    pr(te, s, m, r) = mwl_train_predict(cfg.models{m}, ...
                        F(tr, cols), y(tr), F(te, cols));
                end
            end
        end
    end
    predBF{v} = pr;
    mwl_log('INFO', 'blink-free version %s done elapsed=%.1fmin', versions{v}, toc(t0) / 60);
end

% ---- subject-level comparison, blink-free and original on the same subjects
uS  = unique(subj);
aA  = mwl_subject_acc(predBF{1}, y, subj, 1:nS);
aB  = mwl_subject_acc(predBF{2}, y, subj, 1:nS);
uAll = unique(double(P.subj));
sel  = ismember(uAll, uS);
aA0  = mwl_subject_acc(P.predAll{1}, P.y, P.subj, 1:nS);
aB0  = mwl_subject_acc(P.predAll{2}, P.y, P.subj, 1:nS);
aA0  = aA0(sel);
aB0  = aB0(sel);
gBF  = aB - aA;
gOR  = aB0 - aA0;
pBF  = signrank(aB, aA);
pOR  = signrank(aB0, aA0);
rng(cfg.seed);
bs = zeros(2000, 1);
for b = 1:2000
    bs(b) = mean(gBF(randi(numel(gBF), numel(gBF), 1)));
end
ci = prctile(bs, [2.5 97.5]);
rho = corr(gBF, gOR, 'Type', 'Spearman');

mwl_log('INFO', 'same %d subjects, all 6 sets: original A=%.1f B=%.1f gap=%+.2f p=%.4f', ...
    numel(uS), mean(aA0), mean(aB0), mean(gOR), pOR);
mwl_log('INFO', ['blink-free A=%.1f B=%.1f gap=%+.2f 95%%CI [%+.2f, %+.2f] p=%.4f ' ...
    '(%d subjects)'], mean(aA), mean(aB), mean(gBF), ci(1), ci(2), pBF, numel(uS));
mwl_log('INFO', 'Spearman rho(original gap, blink-free gap) across subjects = %.3f', rho);

setNames = [cfg.bandNames, {'all'}];
for s = 1:nS
    bA = mwl_subject_acc(predBF{1}, y, subj, s);
    bB = mwl_subject_acc(predBF{2}, y, subj, s);
    oA = mwl_subject_acc(P.predAll{1}, P.y, P.subj, s);
    oB = mwl_subject_acc(P.predAll{2}, P.y, P.subj, s);
    oA = oA(sel);
    oB = oB(sel);
    mwl_log('INFO', 'set=%-5s original gap=%+.1f | blink-free gap=%+.1f (A=%.1f B=%.1f)', ...
        setNames{s}, mean(oB - oA), mean(bB - bA), mean(bA), mean(bB));
end

Ts = table(uS, aA, aB, gBF, aA0, aB0, gOR, ...
    'VariableNames', {'Subject', 'AccA_blinkfree', 'AccB_blinkfree', 'GapBlinkfree', ...
    'AccA_orig', 'AccB_orig', 'GapOrig'});
writetable(Ts, fullfile(cfg.resultsDir, sprintf('blinkfree_%s.csv', cfg.tag)));
mwl_log('INFO', 'saved blinkfree_%s.csv sec=%.1f', cfg.tag, toc(t0));
mwl_log('INFO', 'STEP 11 DONE');
end

function [bad, nPk] = blink_mask(frontal, fs)
% Samples within +/-0.4 s of blink-like peaks (both polarities) of the frontal signal.
x   = double(frontal) - median(double(frontal));
thr = 4 * 1.4826 * median(abs(x));
d   = round(0.4 * fs);
[~, p1] = findpeaks(x,  'MinPeakHeight', thr, 'MinPeakDistance', d);
[~, p2] = findpeaks(-x, 'MinPeakHeight', thr, 'MinPeakDistance', d);
pk  = [p1(:); p2(:)];
nPk = numel(pk);
bad = false(size(x));
w   = round(0.4 * fs);
for k = 1:nPk
    a = max(1, pk(k) - w);
    b = min(numel(x), pk(k) + w);
    bad(a:b) = true;
end
end


function [row,nUsed] = features_on_kept_segments(cfg,X,keep,minSegmentSec)
% Compute features independently within each contiguous clean segment.
% Length-weighted averaging avoids artificial joins across deleted blink intervals.
edges = diff([false, logical(keep(:)'), false]);
starts = find(edges == 1);
stops = find(edges == -1) - 1;
minSamples = max(round(minSegmentSec * cfg.fs), cfg.welchWin);
row = zeros(1,numel(cfg.bandNames)*cfg.nChannels*cfg.nFeat);
totalWeight = 0;
nUsed = 0;
for j = 1:numel(starts)
    ix = starts(j):stops(j);
    if numel(ix) < minSamples
        continue
    end
    f = mwl_features(cfg,X(:,ix));
    if any(~isfinite(f))
        continue
    end
    w = numel(ix);
    row = row + w*f;
    totalWeight = totalWeight + w;
    nUsed = nUsed + 1;
end
if totalWeight == 0
    error('No contiguous clean segment of at least %.1f seconds remains.',minSegmentSec);
end
row = row / totalWeight;
end
