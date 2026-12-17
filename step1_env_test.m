function step1_env_test(needEEGLAB)
% Validate core MATLAB; optionally include EEGLAB/ICA integration.
if nargin < 1, needEEGLAB = true; end
cfg = setup_project(needEEGLAB);
mwl_log('INIT', 'step1');
t0 = tic;
mwl_log('INFO', 'matlab=%s', version);
mwl_log('INFO', 'eeglab_tests=%d dataset=%s', needEEGLAB, cfg.dataset);
if needEEGLAB
    mwl_log('INFO', 'eeglab=%s', eeg_getversion);
end

tests = { ...
    'matlab_release',     @t_release; ...
    'toolboxes',          @t_toolboxes; ...
    'features_code',      @t_features; ...
    'classifiers_code',   @t_classifiers; ...
    'subject_metrics',    @t_subject_metrics; ...
    'group_folds',        @t_group_folds; ...
    'preproc_summary_schema', @t_preproc_summary_schema; ...
    'mvar_oos_helpers',   @t_mvar_oos_helpers; ...
    'misc_functions',     @t_misc ...
    };
if needEEGLAB
    tests = [tests; {'eeglab_ica_iclabel', @t_eeglab_sample; 'preprocess_code', @t_preprocess}];
end

nFail = 0;
for i = 1:size(tests, 1)
    t1 = tic;
    try
        tests{i, 2}(cfg);
        mwl_log('INFO', 'test=%s result=PASS sec=%.1f', tests{i, 1}, toc(t1));
    catch ME
        nFail = nFail + 1;
        mwl_log('ERROR', 'test=%s result=FAIL where=%s msg=%s', tests{i, 1}, ...
            mwl_err_where(ME), ME.message);
    end
end

nData = numel(dir(fullfile(cfg.dataDir, 'sub*_*.txt')));
mwl_log('INFO', 'data files in %s: %d (expected %d); use prepare_data(zipPath) if 0', ...
    cfg.dataDir, nData, cfg.nSubjects * numel(cfg.conds));

if nFail == 0
    mwl_log('INFO', 'ENV TEST PASSED (%d tests, %.1f s)', size(tests, 1), toc(t0));
else
    mwl_log('ERROR', 'ENV TEST FAILED (%d of %d tests)', nFail, size(tests, 1));
    error('step1:failed', 'Environment test failed. See the log for details.');
end
end

function t_release(~)
if verLessThan('matlab', '9.10')
    error('MATLAB R2021a or newer is required (found %s).', version);
end
end

function t_toolboxes(~)
need = {'Signal Processing Toolbox', 'Statistics and Machine Learning Toolbox', ...
        'Wavelet Toolbox'};
v    = ver;
miss = need(~ismember(need, {v.Name}));
if ~isempty(miss)
    error('Missing toolbox(es): %s', strjoin(miss, ', '));
end
end

function t_eeglab_sample(~)
p   = fullfile(fileparts(which('eeglab')), 'sample_data');
EEG = mwl_quiet(@pop_loadset, 'filename', 'eeglab_data.set', 'filepath', p);
EEG = mwl_quiet(@pop_select, EEG, 'point', [1 6000]);
EEG = mwl_quiet(@pop_runica, EEG, 'icatype', 'runica', 'pca', 10);
EEG = mwl_quiet(@pop_iclabel, EEG, 'default');
if numel(EEG.etc.ic_classification.ICLabel.classes) ~= 7
    error('ICLabel returned an unexpected class list.');
end
end

function t_preprocess(cfg)
rng(1);
X = (randn(60 * cfg.fs, cfg.nChannels) .^ 3) * randn(cfg.nChannels);
tB  = tic;
out = mwl_preprocess(cfg, X, 'synthetic');
sec = toc(tB);
estMin = sec * (cfg.nSamples / (60 * cfg.fs)) * cfg.nSubjects * numel(cfg.conds) / 60;
mwl_log('INFO', 'benchmark preprocess=%.1fs per 60s of data; step3 estimate=%.0f min', ...
    sec, estMin);
if ~isequal(size(out.A), [cfg.nChannels, 60 * cfg.fs]) && ~cfg.useASR
    error('Unexpected output size from mwl_preprocess.');
end
if ~isequal(size(out.A), size(out.B))
    error('Versions A and B have different sizes.');
end
end

function t_features(cfg)
rng(1);
row = mwl_features(cfg, randn(cfg.nChannels, 20 * cfg.fs));
nExp = numel(cfg.bandNames) * cfg.nChannels * cfg.nFeat;
if numel(row) ~= nExp || any(~isfinite(row))
    error('mwl_features returned %d values (expected %d) or non-finite values.', ...
        numel(row), nExp);
end
if numel(mwl_feature_names(cfg)) ~= nExp
    error('mwl_feature_names length mismatch.');
end
flatRow = mwl_features(cfg, zeros(cfg.nChannels, 20 * cfg.fs));
if numel(flatRow) ~= nExp || any(~isfinite(flatRow))
    error('mwl_features must return finite values for flat/near-zero windows.');
end

% The final gamma PSD band includes its 45 Hz upper edge, matching Step15 dDTF.
nSamples = 20*cfg.fs;
t = (0:nSamples-1)/cfg.fs;
x45 = sin(2*pi*45*t);
gammaRow = mwl_features(cfg,repmat(x45,cfg.nChannels,1));
[pxx,fr] = pwelch(x45,hamming(cfg.welchWin),cfg.welchOvlp,cfg.welchWin,cfg.fs);
gammaIdx = (numel(cfg.bandNames)-1)*cfg.nChannels*cfg.nFeat + cfg.nFeat;
expectedGammaPower = sum(pxx(fr>=cfg.bandEdgesHz(end,1) & ...
    fr<=cfg.bandEdgesHz(end,2))) * (fr(2)-fr(1));
if abs(gammaRow(gammaIdx)-expectedGammaPower) > 1e-10*max(expectedGammaPower,1)
    error('Gamma PSD feature must include the 45 Hz upper boundary.');
end
end

function t_classifiers(cfg)
rng(1);
y  = [zeros(30, 1); ones(30, 1)];
X  = randn(60, 8) + y * 0.5;
tr = [1:25 31:55];
te = [26:30 56:60];
for m = 1:numel(cfg.models)
    yh = mwl_train_predict(cfg.models{m}, X(tr, :), y(tr), X(te, :));
    if numel(yh) ~= numel(te) || any(~isfinite(yh)) || any(~ismember(yh,[0 1]))
        error('Model %s failed on a balanced two-class toy dataset.', cfg.models{m});
    end
end
end

function t_subject_metrics(~)
recordId = repelem((1:6)',3);
subject = repelem([1;1;2;2;3;3],3);
yRec = [0;1;0;1;0;1];
yhRec = [0;0;0;1;0;1];
[ids,acc] = mwl_aggregate_subject_accuracy(yRec,yhRec,recordId,subject);
if ~isequal(ids,[1;2;3]) || max(abs(acc-[0.5;1;1])) > 1e-12
    error('Subject-level aggregation returned incorrect values.');
end
end

function t_group_folds(~)
subject = repelem((1:14)',2);
labels = repmat([0;1],14,1);
folds = mwl_make_folds(subject,7,3,42);
if ~isequal(folds,mwl_make_folds(subject,7,3,42))
    error('Subject-wise fold generation is not deterministic.');
end
for r = 1:size(folds,2)
    for s = 1:14
        if numel(unique(folds(subject == s,r))) ~= 1
            error('Recordings/windows from one subject were split across folds.');
        end
    end
    for k = 1:7
        if ~isequal(unique(labels(folds(:,r) == k))',[0 1])
            error('A subject-grouped fold does not contain both classes.');
        end
    end
end
end

function t_preproc_summary_schema(~)
legacy = table([1;1],["lo";"hi"],[0;1],["sub01_lo.txt";"sub01_hi.txt"], ...
    'VariableNames',{'Subject','Cond','Label','FileName'});
M = mwl_normalize_preproc_summary(legacy,'synthetic legacy summary');
if ~ismember('Condition',M.Properties.VariableNames) || ...
        ~isequal(string(M.Condition),["lo";"hi"])
    error('Legacy Cond column was not normalized to Condition.');
end
conflicting = legacy;
conflicting.Condition = ["hi";"lo"];
try
    mwl_normalize_preproc_summary(conflicting,'synthetic conflicting summary');
    error('Expected conflicting Condition columns to be rejected.');
catch ME
    if ~strcmp(ME.identifier,'mwl:summary:ambiguousCondition')
        rethrow(ME);
    end
end
end

function t_mvar_oos_helpers(~)
rng(17);
nTrain = 600;
nTest = 180;
A1 = 0.65*eye(2);
X = zeros(2,nTrain+nTest);
X(:,1) = randn(2,1);
for t = 2:size(X,2)
    X(:,t) = A1*X(:,t-1) + 0.5*randn(2,1);
end
trainRaw = X(:,1:nTrain);
testRaw = X(:,nTrain+1:end);
[trainData,testData,meta] = mwl_mvar_oos_prepare(trainRaw,testRaw);
[trainData2,~,meta2] = mwl_mvar_oos_prepare(trainRaw,testRaw+10*randn(size(testRaw)));
if max(abs(trainData(:)-trainData2(:))) > 1e-12 || ...
        max(abs(meta.normalizationMean-meta2.normalizationMean)) > 1e-12 || ...
        max(abs(meta.normalizationScale-meta2.normalizationScale)) > 1e-12
    error('OOS preprocessing used held-out samples to fit the training transform.');
end
score = mwl_mvar_oos_score(A1,trainData,testData);
if ~(isfinite(score.testNRMSE) && isfinite(score.baselineNRMSE) && ...
        score.testNRMSE < score.baselineNRMSE && score.nTest == nTest)
    error('One-step-ahead VAR scoring failed its synthetic AR(1) positive control.');
end

% Non-symmetric VAR(2) control checks cross-channel orientation, lag-block
% ordering and the multi-lag companion matrix (the diagonal AR(1) test cannot).
A1multi = [0.55 0.25; -0.20 0.45];
A2multi = [0.12 0.02; 0.04 0.10];
AR2 = [A1multi A2multi];
X2 = zeros(2,nTrain+nTest);
X2(:,1:2) = randn(2,2);
for t = 3:size(X2,2)
    X2(:,t) = A1multi*X2(:,t-1) + A2multi*X2(:,t-2) + 0.5*randn(2,1);
end
score2 = mwl_mvar_oos_score(AR2,X2(:,1:nTrain),X2(:,nTrain+1:end));
score2Transposed = mwl_mvar_oos_score( ...
    [A1multi.' A2multi.'],X2(:,1:nTrain),X2(:,nTrain+1:end));
score2Swapped = mwl_mvar_oos_score( ...
    [A2multi A1multi],X2(:,1:nTrain),X2(:,nTrain+1:end));
if ~(score2.testNRMSE < score2.baselineNRMSE && ...
        score2.testNRMSE < score2Transposed.testNRMSE && ...
        score2.testNRMSE < score2Swapped.testNRMSE && ...
        mwl_mvar_spectral_radius(AR2) < 1)
    error('Non-symmetric VAR(2) coefficient orientation, lag order or stability control failed.');
end
if abs(mwl_mvar_spectral_radius(A1)-0.65) > 1e-10 || ...
        mwl_mvar_spectral_radius(1.05*eye(2)) < 1
    error('VAR companion-matrix stability check failed its stable/unstable controls.');
end
end

function t_misc(~)
R = tiedrank(randn(20, 1));                 %#ok<NASGU>
p = signrank(randn(10, 1) + 1, randn(10, 1));   %#ok<NASGU>
if ~exist('exportgraphics', 'file')
    error('exportgraphics not found (MATLAB R2020a or newer is required).');
end
end
