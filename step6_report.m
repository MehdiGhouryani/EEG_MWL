function step6_report()
% Step 6: paper-style tables, A vs B comparison (subject-level paired test), figures,
% and one summary text file with the key numbers.
cfg = setup_project(false);
mwl_log('INIT', 'step6');
t0 = tic;

resFile  = fullfile(cfg.resultsDir, sprintf('results_all_%s.csv', cfg.tag));
predFile = fullfile(cfg.resultsDir, sprintf('predictions_%s.mat', cfg.tag));
sumFile  = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
mwl_require_file(resFile,  'step5_classify');
mwl_require_file(predFile, 'step5_classify');
mwl_require_file(sumFile,  'step3_preprocess');

T = readtable(resFile);
T.Ver = string(T.Ver);  T.Set = string(T.Set);  T.Model = string(T.Model);
S = readtable(sumFile);
setOrder = [sprintf("top%d", cfg.topK), string(cfg.bandNames), "all"];
txt = {sprintf('EEG_MWL summary | dataset=%s tag=%s | %s', cfg.dataset, cfg.tag, ...
    datestr(now, 'yyyy-mm-dd HH:MM'))};

% 1) paper-style tables: top 3 models per feature set
for v = ["A", "B"]
    parts = cell(numel(setOrder), 1);
    for j = 1:numel(setOrder)
        Ts = T(T.Ver == v & T.Set == setOrder(j), :);
        Ts = Ts(isfinite(Ts.Acc), :);
        Ts = sortrows(Ts, {'Acc', 'F1'}, 'descend');
        Ts = Ts(1:min(3, height(Ts)), :);
        parts{j} = Ts(:, {'Set', 'Model', 'Acc', 'Prec', 'Rec', 'F1'});
    end
    rows = vertcat(parts{:});
    rows.Properties.VariableNames = {'FeatureSet', 'Model', 'Accuracy', ...
        'Precision', 'Recall', 'F1'};
    writetable(rows, fullfile(cfg.resultsDir, sprintf('table_%s_%s.csv', v, cfg.tag)));
    mwl_log('INFO', 'saved table_%s_%s.csv rows=%d', v, cfg.tag, height(rows));
end

% 2) comparison per feature set (mean over models and best model)
nSet = numel(setOrder);
bestA = zeros(nSet, 1);  bestB = zeros(nSet, 1);
meanA = zeros(nSet, 1);  meanB = zeros(nSet, 1);
for i = 1:nSet
    a = T.Acc(T.Ver == "A" & T.Set == setOrder(i));
    b = T.Acc(T.Ver == "B" & T.Set == setOrder(i));
    bestA(i) = max(a, [], 'omitnan');  bestB(i) = max(b, [], 'omitnan');
    meanA(i) = mean(a, 'omitnan');  meanB(i) = mean(b, 'omitnan');
end
C = table(setOrder', bestA, bestB, bestB - bestA, meanA, meanB, meanB - meanA, ...
    'VariableNames', {'FeatureSet', 'BestAcc_A', 'BestAcc_B', 'BestDiff', ...
    'MeanAcc_A', 'MeanAcc_B', 'MeanDiff'});
writetable(C, fullfile(cfg.resultsDir, sprintf('compare_sets_%s.csv', cfg.tag)));
txt{end + 1} = 'config-mean accuracy over models (A = eye kept, B = eye ICs removed):';
for i = 1:nSet
    mwl_log('INFO', 'set=%s meanAcc A=%.1f B=%.1f diff=%+.1f | best A=%.1f B=%.1f', ...
        setOrder(i), meanA(i), meanB(i), meanB(i) - meanA(i), bestA(i), bestB(i));
    txt{end + 1} = sprintf('  %-7s A=%.1f B=%.1f diff=%+.1f', setOrder(i), ...
        meanA(i), meanB(i), meanB(i) - meanA(i)); %#ok<AGROW>
end

% 3) subject-level paired test (unit of analysis = subject; mean over models)
P = load(predFile);
subjList = unique(P.subj);
nSub = numel(subjList);
nS   = numel(P.setNames);
subjAcc = cell(1, 2);
for v = 1:2
    pr = P.predAll{v};                               % n x sets x models x reps
    ok = double(pr == P.y);
    ok(isnan(pr)) = NaN;
    ok = mean(ok, 4, 'omitnan');                     % mean over repeats
    a  = zeros(nSub, nS, numel(P.modelNames));
    for k = 1:nSub
        a(k, :, :) = mean(ok(P.subj == subjList(k), :, :), 1, 'omitnan');
    end
    subjAcc{v} = 100 * mean(a, 3, 'omitnan');        % nSub x sets
end
Set   = [string(P.setNames(:)); "overall"];
R     = zeros(nS + 1, 5);
for s = 1:nS
    R(s, :) = compare_paired(subjAcc{1}(:, s), subjAcc{2}(:, s));
end
oA = mean(subjAcc{1}, 2, 'omitnan');
oB = mean(subjAcc{2}, 2, 'omitnan');
R(nS + 1, :) = compare_paired(oA, oB);
rng(cfg.seed);
dOv = oB - oA;
ci  = prctile(mean(dOv(randi(nSub, nSub, 2000)), 1), [2.5 97.5]);
Rt = table(Set, R(:, 1), R(:, 2), R(:, 2) - R(:, 1), R(:, 3), R(:, 4), R(:, 5), ...
    'VariableNames', {'Set', 'MeanAcc_A', 'MeanAcc_B', 'Diff', 'SubjImproved', ...
    'SubjWorse', 'P_signrank'});
writetable(Rt, fullfile(cfg.resultsDir, sprintf('subject_test_%s.csv', cfg.tag)));
txt{end + 1} = sprintf('subject-level paired test (n=%d subjects):', nSub);
for s = 1:nS + 1
    mwl_log('INFO', 'subjects set=%s A=%.1f B=%.1f diff=%+.1f improved=%d worse=%d p=%.4f', ...
        Set(s), R(s, 1), R(s, 2), R(s, 2) - R(s, 1), R(s, 3), R(s, 4), R(s, 5));
    txt{end + 1} = sprintf('  %-8s A=%.1f B=%.1f diff=%+.1f improved=%d worse=%d p=%.4f', ...
        Set(s), R(s, 1), R(s, 2), R(s, 2) - R(s, 1), R(s, 3), R(s, 4), R(s, 5)); %#ok<AGROW>
end
mwl_log('INFO', 'overall diff(B-A)=%+.2f 95%%CI [%+.2f, %+.2f] (subject bootstrap)', ...
    mean(dOv), ci(1), ci(2));
mwl_log('INFO', 'note: per-set p-values are uncorrected; "overall" is the main test');
txt{end + 1} = sprintf('overall diff(B-A)=%+.2f, 95%% CI [%+.2f, %+.2f]', mean(dOv), ci(1), ci(2));

% 4) figure: mean accuracy per feature set, A vs B
fig = figure('Visible', 'off');
bar(categorical(setOrder, setOrder), [meanA, meanB]);
ylabel('Mean accuracy over models (%)');
legend({'A: eye kept', 'B: eye ICs removed'}, 'Location', 'best');
title('Accuracy by feature set');
grid on;
exportgraphics(fig, fullfile(cfg.figDir, sprintf('acc_by_set_%s.png', cfg.tag)), ...
    'Resolution', 200);
close(fig);

% 5) eye-removal facts and example figure (recording with the largest AF3/AF4 reduction)
txt{end + 1} = sprintf(['eye removal: eyeICs mean lo=%.2f hi=%.2f | recordings with eyeICs=%d of %d | ' ...
    'frontal variance removed mean=%.1f%%'], mean(S.EyeICs(S.Label == 0)), ...
    mean(S.EyeICs(S.Label == 1)), sum(S.EyeICs > 0), height(S), mean(S.FrontalRed_pct));
[maxRed, i] = max(S.FrontalRed_pct);
if ~(maxRed > 1)
    mwl_log('WARN', 'AF3/AF4 variance reduction is below 1%% in all recordings; B is almost identical to A');
    txt{end + 1} = 'WARNING: eye removal changed the data by less than 1%; A and B are almost identical';
else
    fname = char(string(S.FileName(i)));
    D  = load(fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']), 'dataA', 'dataB');
    nPlot = min(20 * cfg.fs, size(D.dataA, 2));
    t  = (0:nPlot - 1) / cfg.fs;
    ch = {'AF3', 'AF4'};
    fig = figure('Visible', 'off', 'Position', [100 100 900 500]);
    for k = 1:2
        c = find(strcmp(cfg.chanNames, ch{k}));
        subplot(2, 1, k);
        plot(t, D.dataA(c, 1:nPlot), 'Color', [0.7 0.7 0.7]); hold on;
        plot(t, D.dataB(c, 1:nPlot), 'b');
        ylabel([ch{k} ' (uV)']);
        if k == 1
            title(sprintf('%s: A (gray) vs B (blue), variance removed %.0f%%', fname, maxRed), ...
                'Interpreter', 'none');
        end
    end
    xlabel('Time (s)');
    exportgraphics(fig, fullfile(cfg.figDir, sprintf('eye_example_%s.png', cfg.tag)), ...
        'Resolution', 200);
    close(fig);
end

% 6) summary text file
fid = fopen(fullfile(cfg.resultsDir, sprintf('summary_%s.txt', cfg.tag)), 'w');
if fid > 0
    fprintf(fid, '%s\n', txt{:});
    fclose(fid);
end
mwl_log('INFO', 'saved summary_%s.txt; figures in %s sec=%.1f', cfg.tag, cfg.figDir, toc(t0));
mwl_log('INFO', 'STEP 6 DONE');
end

function r = compare_paired(a, b)
% [mean(a) mean(b) #b>a #b<a signrank p] for paired per-subject accuracies.
d = b - a;
if all(d == 0 | isnan(d))
    p = 1;
else
    p = NaN;
    try
        p = signrank(b, a);
    catch
    end
end
r = [mean(a, 'omitnan'), mean(b, 'omitnan'), sum(d > 0), sum(d < 0), p];
end
