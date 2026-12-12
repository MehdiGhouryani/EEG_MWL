function step12_protocol_sensitivity()
% Step 12 (diagnostic): quantify how the split unit changes the gamma+NN result.
% Tracks:
%   record_holdout_70_30 : random recording-level stratified 70/30 holdout
%   subject_holdout_70_30: hold out complete subjects (both lo and hi recordings)
%   record_7fold         : random recording-level 7-fold CV
%   subject_7fold        : grouped subject-wise 7-fold CV
%
% Targets: gamma+NN (paper's Statistical+PSD/Gamma/NN route, approximate current features)
%          all+SVM (current strongest A baseline).
% This is a protocol sensitivity analysis, NOT an exact paper reproduction:
% the paper's relationship between 70/30 and 7-fold CV is ambiguous.
cfg = setup_project(false);
mwl_log('INIT', 'step12');
t0 = tic;

featFile = fullfile(cfg.resultsDir, sprintf('features_%s.mat', cfg.tag));
mwl_require_file(featFile, 'step4_features');
L = load(featFile);
y = double(L.meta.Label(:));
subj = double(L.meta.Subject(:));
n = numel(y);
if numel(unique(y)) ~= 2 || numel(unique(subj)) < cfg.nFold
    error('step12:input', 'Expected binary labels and at least nFold distinct subjects.');
end
u = unique(subj);
for i = 1:numel(u)
    if numel(unique(y(subj == u(i)))) ~= 2
        error('step12:subjectPair', 'Each subject must have both low and high recordings.');
    end
end

nB = numel(cfg.bandNames);
perBand = cfg.nChannels * cfg.nFeat;
targets = struct( ...
    'name', {'gamma', 'all'}, ...
    'model', {'NN', 'SVM'}, ...
    'cols', {(nB - 1) * perBand + (1:perBand), 1:size(L.FA, 2)});
versions = {'A', 'B'};
Fs = {L.FA, L.FB};
nHold = 20;
nRepCV = min(cfg.nRep, 3);
raw = table(strings(0,1), strings(0,1), strings(0,1), strings(0,1), ...
    zeros(0,1), zeros(0,1), zeros(0,1), zeros(0,1), zeros(0,1), ...
    'VariableNames', {'Track','Version','FeatureSet','Model','Repeat', ...
    'Accuracy','Precision','Recall','F1'});

for t = 1:numel(targets)
    cols = targets(t).cols;
    for v = 1:numel(versions)
        F = Fs{v}(:, cols);
        for r = 1:nHold
            % P1: recording-level random 70/30; paired A/B split via fixed seed.
            rng(cfg.seed + 1000 * r);
            cp = cvpartition(y, 'HoldOut', 0.30);
            tr = training(cp); te = test(cp);
            yh = mwl_train_predict(targets(t).model, F(tr,:), y(tr), F(te,:));
            raw = add_result(raw, 'record_holdout_70_30', versions{v}, ...
                targets(t).name, targets(t).model, r, calc_metrics(y(te), yh));

            % S1: group holdout; both conditions from each subject remain together.
            rng(cfg.seed + 2000 * r);
            p = u(randperm(numel(u)));
            nTest = max(1, round(0.30 * numel(u)));
            te = ismember(subj, p(1:nTest));
            tr = ~te;
            yh = mwl_train_predict(targets(t).model, F(tr,:), y(tr), F(te,:));
            raw = add_result(raw, 'subject_holdout_70_30', versions{v}, ...
                targets(t).name, targets(t).model, r, calc_metrics(y(te), yh));
        end

        % P2: random recording-level 7-fold CV.
        for r = 1:nRepCV
            rng(cfg.seed + 3000 * r);
            cp = cvpartition(y, 'KFold', cfg.nFold);
            yh = nan(n, 1);
            for k = 1:cfg.nFold
                tr = training(cp, k); te = test(cp, k);
                yh(te) = mwl_train_predict(targets(t).model, F(tr,:), y(tr), F(te,:));
            end
            raw = add_result(raw, 'record_7fold', versions{v}, ...
                targets(t).name, targets(t).model, r, calc_metrics(y, yh));
        end

        % S2: grouped subject-wise 7-fold CV.
        folds = mwl_make_folds(subj, cfg.nFold, nRepCV, cfg.seed);
        for r = 1:nRepCV
            rng(cfg.seed + 4000 * r);
            yh = nan(n, 1);
            for k = 1:cfg.nFold
                tr = folds(:, r) ~= k; te = ~tr;
                yh(te) = mwl_train_predict(targets(t).model, F(tr,:), y(tr), F(te,:));
            end
            raw = add_result(raw, 'subject_7fold', versions{v}, ...
                targets(t).name, targets(t).model, r, calc_metrics(y, yh));
        end
    end
end

[ G, track, ver, setName, modelName ] = findgroups( ...
    raw.Track, raw.Version, raw.FeatureSet, raw.Model);
AccuracyMean = splitapply(@(x) mean(x, 'omitnan'), raw.Accuracy, G);
AccuracySD = splitapply(@(x) std(x, 'omitnan'), raw.Accuracy, G);
PrecisionMean = splitapply(@(x) mean(x, 'omitnan'), raw.Precision, G);
RecallMean = splitapply(@(x) mean(x, 'omitnan'), raw.Recall, G);
F1Mean = splitapply(@(x) mean(x, 'omitnan'), raw.F1, G);
NValid = splitapply(@(x) sum(isfinite(x)), raw.Accuracy, G);
summary = table(track, ver, setName, modelName, AccuracyMean, AccuracySD, ...
    PrecisionMean, RecallMean, F1Mean, NValid, ...
    'VariableNames', {'Track','Version','FeatureSet','Model','AccuracyMean', ...
    'AccuracySD','PrecisionMean','RecallMean','F1Mean','NValid'});

writetable(raw, fullfile(cfg.resultsDir, sprintf('protocol_sensitivity_raw_%s.csv', cfg.tag)));
writetable(summary, fullfile(cfg.resultsDir, sprintf('protocol_sensitivity_%s.csv', cfg.tag)));
for i = 1:height(summary)
    mwl_log('INFO', 'track=%s version=%s %s+%s acc=%.2f sd=%.2f n=%d', ...
        summary.Track(i), summary.Version(i), summary.FeatureSet(i), summary.Model(i), ...
        summary.AccuracyMean(i), summary.AccuracySD(i), summary.NValid(i));
end
mwl_log('INFO', 'saved protocol_sensitivity outputs sec=%.1f', toc(t0));
mwl_log('INFO', 'STEP 12 DONE');
end

function T = add_result(T, track, version, featureSet, model, rep, metrics)
row = table(string(track), string(version), string(featureSet), string(model), ...
    rep, metrics(1), metrics(2), metrics(3), metrics(4), ...
    'VariableNames', T.Properties.VariableNames);
T(end + 1, :) = row;
end

function m = calc_metrics(y, yh)
% [accuracy precision recall F1]; positive class = 1 (high MWL).
if numel(y) ~= numel(yh) || any(~isfinite(yh))
    m = [NaN NaN NaN NaN];
    return
end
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
