function step13_mvar_fit_validate()
% Step 13: fit and validate time-varying MVAR models using SIFT 1.6.
% Paper settings: sliding window = 6 s, step = 4 s (37 windows per 150 s recording).
% Model order is selected by AIC from the configured range, then one order is
% fixed as ceil(mean(AIC-optimal order across windows)) for the final fit.
% Both preprocessing versions A and B are processed independently.
cfg = setup_project(true);
mwl_log('INIT', 'step13');

required = {'pop_pre_prepData','pop_est_selModelOrder','pop_est_fitMVAR', ...
    'pop_est_validateMVAR','est_dispMVARParamCheck'};
if strcmpi(cfg.siftAlgorithm,'Group Lasso (ADMM)')
    required = [required, {'mvar_glADMM','admm_gl'}];
end
for k = 1:numel(required)
    if isempty(which(required{k}))
        error('step13:noSIFT', 'Required SIFT function not found: %s. Install a compatible SIFT release.', required{k});
    end
end

sumFile = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
mwl_require_file(sumFile, 'step3_preprocess');
M = readtable(sumFile);
M = mwl_normalize_preproc_summary(M,sumFile);
if ~isempty(cfg.siftSubjectSubset)
    M = M(ismember(M.Subject,cfg.siftSubjectSubset),:);
    expectedRecordings = numel(cfg.siftSubjectSubset) * numel(cfg.conds);
    if height(M) ~= expectedRecordings
        error('step13:subsetRecordings', ...
            'SIFT smoke subset requested %d subjects; found %d matching recordings, expected %d.', ...
            numel(cfg.siftSubjectSubset),height(M),expectedRecordings);
    end
    mwl_log('WARN','SMOKE MODE: processing only subjects %s; do not use this index for final classification.', ...
        strjoin(string(cfg.siftSubjectSubset),','));
else
    if height(M) ~= cfg.nSubjects * numel(cfg.conds)
        error('step13:recordings', 'Expected %d recordings, found %d.', ...
            cfg.nSubjects * numel(cfg.conds), height(M));
    end
end
expectedSubjectCount = cfg.nSubjects;
if ~isempty(cfg.siftSubjectSubset)
    expectedSubjectCount = numel(cfg.siftSubjectSubset);
end
if any(~ismember(string(M.Condition),string(cfg.conds))) || ...
        numel(unique(string(M.Subject)+"_"+string(M.Condition))) ~= height(M) || ...
        numel(unique(M.Subject)) ~= expectedSubjectCount || ...
        numel(unique(string(M.FileName))) ~= height(M) || ...
        any(M.Label ~= double(string(M.Condition) == "hi"))
    error('step13:recordingMetadata', ...
        'Preprocessing index has invalid conditions/labels, duplicate recordings, or an unexpected subject count.');
end
if ~isfolder(cfg.siftDir), mkdir(cfg.siftDir); end

n = height(M);
versions = {'A','B'};
nRuns = n * numel(versions);
Subject = zeros(nRuns,1);
Label = zeros(nRuns,1);
Condition = strings(nRuns,1);
FileName = strings(nRuns,1);
Version = strings(nRuns,1);
ModelOrder = nan(nRuns,1);
NumWindows = zeros(nRuns,1);
CacheFile = strings(nRuns,1);
Status = strings(nRuns,1);
row = 0;
nNew = 0;
nCached = 0;
nFail = 0;
t0 = tic;

if strcmpi(cfg.siftAlgorithm,'Vieira-Morf')
    ratioLogLevel = 'WARN';
else
    ratioLogLevel = 'INFO'; % SIFT's ratio heuristic is for unconstrained VAR estimators
end
mwl_log('INFO', ['SIFT config=%s algorithm=%s window=%.1fs step=%.1fs ' ...
    'orderRange=[%d %d] criterion=%s'], cfg.siftTag, cfg.siftAlgorithm, ...
    cfg.siftWindowLengthSec, cfg.siftWindowStepSec, cfg.siftMorderRange(1), ...
    cfg.siftMorderRange(2), cfg.siftOrderCriterion);

for i = 1:n
    fname = char(string(M.FileName(i)));
    preFile = fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']);
    if ~isfile(preFile)
        for v = 1:numel(versions)
            row = row + 1;
            [Subject,Label,Condition,FileName,Version,CacheFile,Status] = ...
                set_row(Subject,Label,Condition,FileName,Version,CacheFile,Status, ...
                row,M,i,versions{v},"missing_preproc","");
        end
        nFail = nFail + numel(versions);
        mwl_log('ERROR', 'missing preprocessing cache for %s', fname);
        continue
    end

    try
        D = load(preFile, 'dataA', 'dataB');
        if ~isfield(D,'dataA') || ~isfield(D,'dataB')
            error('preprocessing cache must contain dataA and dataB');
        end
    catch ME
        for v = 1:numel(versions)
            row = row + 1;
            [Subject,Label,Condition,FileName,Version,CacheFile,Status] = ...
                set_row(Subject,Label,Condition,FileName,Version,CacheFile,Status, ...
                row,M,i,versions{v},"invalid_preproc","");
        end
        nFail = nFail + numel(versions);
        mwl_log('ERROR', 'cannot load preprocessing cache for %s: %s', fname, ME.message);
        continue
    end
    src = dir(preFile);
    for v = 1:numel(versions)
        row = row + 1;
        versionName = versions{v};
        outFile = fullfile(cfg.siftDir, sprintf('%s_%s.mat', erase(fname,'.txt'), versionName));
        CacheFile(row) = string(outFile);
        [Subject,Label,Condition,FileName,Version,CacheFile,Status] = ...
            set_row(Subject,Label,Condition,FileName,Version,CacheFile,Status, ...
            row,M,i,versionName,"pending",outFile);

        % Reuse only a complete cache created from the current preprocessing cache and SIFT config.
        if isfile(outFile)
            try
                vars = whos('-file', outFile);
                names = {vars.name};
                if ~all(ismember({'EEG','mwlSiftInfo'}, names))
                    error('SIFT cache is missing EEG or metadata');
                end
                C = load(outFile, 'mwlSiftInfo');
                if ~all(isfield(C.mwlSiftInfo, {'whitenessPassMean','consistencyMean','stabilityMean', ...
                        'parameterToSampleRatio','effectiveChannelRank','regularization', ...
                        'orderCriterionInterpretation'})) || ...
                        ~strcmp(C.mwlSiftInfo.siftTag, cfg.siftTag) || ...
                        ~strcmp(C.mwlSiftInfo.version, versionName) || ...
                        ~strcmp(C.mwlSiftInfo.condition,char(string(M.Condition(i)))) || ...
                        ~strcmp(C.mwlSiftInfo.fileName,fname) || ...
                        C.mwlSiftInfo.subject ~= M.Subject(i) || ...
                        C.mwlSiftInfo.label ~= M.Label(i) || ...
                        abs(C.mwlSiftInfo.sourceCacheDatenum - src.datenum) > 1e-10 || ...
                        C.mwlSiftInfo.numWindows ~= 37 || ...
                        C.mwlSiftInfo.stabilityMean < 1 || ...
                        (strcmpi(cfg.siftAlgorithm,'Vieira-Morf') && ...
                         C.mwlSiftInfo.parameterToSampleRatio > 1)
                    error('stale or incomplete SIFT cache');
                end
                ModelOrder(row) = C.mwlSiftInfo.modelOrder;
                NumWindows(row) = C.mwlSiftInfo.numWindows;
                Status(row) = "cached";
                nCached = nCached + 1;
                continue
            catch ME
                mwl_log('WARN', 'SIFT cache invalid for %s/%s (%s); rebuilding', ...
                    fname, versionName, ME.message);
            end
        end

        try
            if strcmp(versionName, 'A')
                X = double(D.dataA);
            else
                X = double(D.dataB);
            end
            if size(X,1) ~= cfg.nChannels || size(X,2) ~= cfg.nSamples
                error('expected %d x %d data, found %d x %d', ...
                    cfg.nChannels, cfg.nSamples, size(X,1), size(X,2));
            end

            effectiveRank = rank(single(X)); % use source-cache precision when estimating numerical rank
            if effectiveRank < cfg.nChannels
                mwl_log('WARN', ['record=%s version=%s channel data rank=%d/%d; ' ...
                    'CAR/reference may make the 14-channel MVAR system rank-deficient.'], ...
                    fname,versionName,effectiveRank,cfg.nChannels);
            end
            EEG = mwl_make_eeg(cfg, X);
            EEG.times = (0:EEG.pnts-1) / cfg.fs * 1000; % EEGLAB time vector in ms
            EEG.condition = char(string(M.Condition(i)));
            EEG.setname = sprintf('%s_%s', erase(fname,'.txt'), versionName);

            % Initialize SIFT's CAT structure; preserve the already-filtered/car-referenced EEG.
            EEG = pop_pre_prepData(EEG, 'nogui', ...
                'SignalType', 'Channels', 'DifferenceData', 0, ...
                'Detrend', 0, 'NormalizeData', 0, 'verb', 1);

            modelingApproach = {'Segmentation VAR', ...
                'algorithm', {cfg.siftAlgorithm}, ...
                'winStartIdx', [], ...
                'winlen', cfg.siftWindowLengthSec, ...
                'winstep', cfg.siftWindowStepSec, ...
                'taperfcn', cfg.siftTaper, ...
                'epochTimeLims', [], ...
                'prctWinToSample', 100, ...
                'normalize', {'method', cfg.siftNormalizeMethods}, ...
                'detrend', {'method', {cfg.siftDetrendMethod}}, ...
                'verb', 1};

            % SIFT's own preflight check reports the data-to-parameter ratio.
            % With 14 channels and 6 s windows, an unconstrained VAR may be
            % underdetermined; preserve the warning rather than hiding it.
            [preflightCode,preflightText] = est_dispMVARParamCheck(EEG, ...
                struct('morder',cfg.siftMorderRange,'winlen',cfg.siftWindowLengthSec, ...
                'winstep',cfg.siftWindowStepSec,'verb',1),false);
            if isa(preflightCode,'MException')
                error('step13:mvarPreflight','SIFT preflight failed: %s',preflightCode.message);
            elseif strcmp(preflightCode,'error')
                error('step13:mvarPreflight','SIFT rejected configured MVAR parameters: %s',preflightText);
            elseif strcmp(preflightCode,'warning')
                mwl_log(ratioLogLevel,'MVAR parameter preflight for %s/%s: %s', ...
                    fname,versionName,strrep(preflightText,sprintf('\n'),' | '));
            end
            maxOrderRatio = EEG.CAT.nbchan^2 * cfg.siftMorderRange(2) / ...
                (round(cfg.siftWindowLengthSec*cfg.fs) * EEG.CAT.trials);
            if strcmpi(cfg.siftAlgorithm,'Vieira-Morf') && maxOrderRatio > 1
                error('step13:orderRangeUnderdetermined', ...
                    ['Configured search maximum p=%d gives parameter/sample ratio %.3f (>1). ' ...
                     'SIFT order selection fits candidate orders before the final order is known. ' ...
                     'Set MWL_SIFT_MORDER_MAX to at most %d, or use a regularized estimator.'], ...
                    cfg.siftMorderRange(2),maxOrderRatio, ...
                    floor(round(cfg.siftWindowLengthSec*cfg.fs)*EEG.CAT.trials/EEG.CAT.nbchan^2));
            end

            if strcmpi(cfg.siftAlgorithm,'Group Lasso (ADMM)')
                mwl_log('WARN', ['SIFT AIC uses dense parameter count M^2*p; it does not ' ...
                    'adjust the penalty for Group Lasso sparsity/effective degrees of freedom. ' ...
                    'Treat this order selection as exploratory until out-of-sample order ' ...
                    'validation is performed.']);
            end

            EEG = pop_est_selModelOrder(EEG, 'nogui', ...
                'modelingApproach', modelingApproach, ...
                'morderRange', cfg.siftMorderRange, ...
                'downdate', cfg.siftDowndate, ...
                'icselector', {cfg.siftOrderCriterion}, ...
                'verb', 1);

            if ~isfield(EEG.CAT, 'IC') || ~isfield(EEG.CAT.IC, cfg.siftOrderCriterion)
                error('SIFT did not return the requested %s model-order criterion.', ...
                    cfg.siftOrderCriterion);
            end
            orderByWindow = EEG.CAT.IC.(cfg.siftOrderCriterion).popt(:);
            orderByWindow = orderByWindow(isfinite(orderByWindow));
            if numel(orderByWindow) ~= 37
                error('Expected 37 valid AIC window orders; received %d.', numel(orderByWindow));
            end
            modelOrder = ceil(mean(orderByWindow));
            if modelOrder < cfg.siftMorderRange(1) || modelOrder > cfg.siftMorderRange(2)
                error('Selected model order %d is outside the configured range.', modelOrder);
            end

            [selectedCode,selectedText] = est_dispMVARParamCheck(EEG, ...
                struct('morder',modelOrder,'winlen',cfg.siftWindowLengthSec, ...
                'winstep',cfg.siftWindowStepSec,'verb',1),false);
            if isa(selectedCode,'MException')
                error('step13:selectedMVARPreflight','SIFT selected-order preflight failed: %s',selectedCode.message);
            elseif strcmp(selectedCode,'error')
                error('step13:selectedMVARPreflight','SIFT rejected selected model order %d: %s', ...
                    modelOrder,selectedText);
            elseif strcmp(selectedCode,'warning')
                mwl_log(ratioLogLevel,'selected MVAR order check for %s/%s: %s', ...
                    fname,versionName,strrep(selectedText,sprintf('\n'),' | '));
            end
            % Mirror SIFT's own M^2*p/(windowSamples*trials) calculation.
            parameterRatio = EEG.CAT.nbchan^2 * modelOrder / ...
                (round(cfg.siftWindowLengthSec * cfg.fs) * EEG.CAT.trials);
            if strcmpi(cfg.siftAlgorithm,'Vieira-Morf') && parameterRatio > 1
                error('step13:underdeterminedMVAR', ...
                    ['Selected VAR order %d gives parameter/sample ratio %.3f (>1) ' ...
                     'for an unregularized Vieira-Morf fit. Do not estimate dDTF; ' ...
                     'use a justified lower order or a regularized estimator.'], ...
                    modelOrder,parameterRatio);
            end

            % Reuse the exact modeling configuration used during order selection.
            fitCfg = EEG.CAT.configs.est_selModelOrder.modelingApproach;
            EEG = pop_est_fitMVAR(EEG, 'nogui', fitCfg, ...
                'ModelOrder', modelOrder, 'verb', 1);
            EEG = pop_est_validateMVAR(EEG, 'nogui', ...
                'checkWhiteness', true, 'checkConsistency', true, ...
                'checkStability', true, 'plot', false, 'verb', 1);

            if ~isfield(EEG.CAT, 'MODEL') || isempty(EEG.CAT.MODEL) || ...
                    ~isfield(EEG.CAT, 'VALIDATION')
                error('SIFT did not return both MODEL and VALIDATION structures.');
            end

            V = EEG.CAT.VALIDATION;
            if isempty(V.whitestats) || isempty(V.PCstats) || isempty(V.stabilitystats)
                error('SIFT returned empty whiteness, consistency or stability diagnostics.');
            end
            if ~isstruct(V.PCstats) || ~isfield(V.PCstats,'PC') || ...
                    ~isstruct(V.stabilitystats) || ~isfield(V.stabilitystats,'stability')
                error('Unexpected SIFT validation structure; expected PCstats.PC and stabilitystats.stability.');
            end
            consistencyByWindow = double(V.PCstats.PC(:));
            stabilityByWindow = double(V.stabilitystats.stability(:));
            if numel(consistencyByWindow) ~= 37 || numel(stabilityByWindow) ~= 37
                error('Expected 37 consistency and stability diagnostics per recording.');
            end
            if any(~isfinite(consistencyByWindow)) || any(~isfinite(stabilityByWindow))
                error('SIFT consistency/stability diagnostics contain non-finite values.');
            end
            if any(stabilityByWindow < 1)
                error('step13:unstableModel', ...
                    'At least one of the 37 MVAR windows is unstable; do not extract causal connectivity.');
            end
            consistencyMean = mean(consistencyByWindow, 'omitnan');
            stabilityMean = mean(stabilityByWindow, 'omitnan');

            % SIFT stores one residual-whiteness result per test and window.
            whiteNames = fieldnames(V.whitestats);
            whitenessPassByTest = struct();
            whiteRates = [];
            for wi = 1:numel(whiteNames)
                ws = V.whitestats.(whiteNames{wi});
                if isstruct(ws) && isfield(ws,'w') && ~isempty(ws.w)
                    rate = mean(double(ws.w(:)), 'omitnan');
                    whitenessPassByTest.(whiteNames{wi}) = rate;
                    whiteRates(end+1) = rate; %#ok<AGROW>
                end
            end
            if isempty(whiteRates)
                error('SIFT returned no per-window residual-whiteness pass flags.');
            end
            whitenessPassMean = mean(whiteRates, 'omitnan');
            orderCriterionInterpretation = ...
                'SIFT information criterion uses dense parameter count M^2*p';
            if strcmpi(cfg.siftAlgorithm,'Group Lasso (ADMM)')
                orderCriterionInterpretation = ...
                    'Exploratory: dense M^2*p AIC penalty is not adjusted for Group Lasso effective degrees of freedom';
            end

            % Preserve the regularization settings exposed by SIFT's fitted MODEL.
            % With ADMM's default empty lambda, SIFT chooses lambda internally
            % per window (0.1 * lambda_max); the MODEL retains the empty setting,
            % not the realized per-window values.
            regularizationInfo = struct( ...
                'mode','none', ...
                'lambda',[], ...
                'rho',[], ...
                'alpha',[], ...
                'lambdaMode','not_applicable');
            if strcmpi(cfg.siftAlgorithm,'Group Lasso (ADMM)')
                if ~all(isfield(EEG.CAT.MODEL,{'lambda','rho','alpha'}))
                    error('SIFT ADMM MODEL is missing lambda/rho/alpha metadata.');
                end
                regularizationInfo.mode = 'Group Lasso (ADMM)';
                regularizationInfo.lambda = EEG.CAT.MODEL.lambda;
                regularizationInfo.rho = EEG.CAT.MODEL.rho;
                regularizationInfo.alpha = EEG.CAT.MODEL.alpha;
                if isempty(EEG.CAT.MODEL.lambda)
                    regularizationInfo.lambdaMode = ...
                        'SIFT internal per-window heuristic: 0.1 * lambda_max; realized values are not exposed in MODEL';
                else
                    regularizationInfo.lambdaMode = 'explicit fixed lambda';
                end
            end

            mwlSiftInfo = struct( ...
                'siftTag', cfg.siftTag, ...
                'version', versionName, ...
                'subject', M.Subject(i), ...
                'label', M.Label(i), ...
                'condition', char(string(M.Condition(i))), ...
                'fileName', fname, ...
                'sourceCache', preFile, ...
                'sourceCacheDatenum', src.datenum, ...
                'windowLengthSec', cfg.siftWindowLengthSec, ...
                'windowStepSec', cfg.siftWindowStepSec, ...
                'numWindows', numel(orderByWindow), ...
                'modelOrderRange', cfg.siftMorderRange, ...
                'orderCriterion', cfg.siftOrderCriterion, ...
                'orderCriterionInterpretation', orderCriterionInterpretation, ...
                'orderByWindow', orderByWindow, ...
                'modelOrder', modelOrder, ...
                'parameterToSampleRatio', parameterRatio, ...
                'effectiveChannelRank', effectiveRank, ...
                'consistencyMean', consistencyMean, ...
                'consistencyByWindow', consistencyByWindow, ...
                'stabilityMean', stabilityMean, ...
                'stabilityByWindow', stabilityByWindow, ...
                'whitenessPassMean', whitenessPassMean, ...
                'whitenessPassByTest', whitenessPassByTest, ...
                'algorithm', cfg.siftAlgorithm, ...
                'regularization', regularizationInfo, ...
                'taper', cfg.siftTaper, ...
                'frequencyRangeHz', [2 45], ...
                'matlabVersion', version('-release'));
            save(outFile, 'EEG', 'mwlSiftInfo', '-v7.3');

            ModelOrder(row) = modelOrder;
            NumWindows(row) = numel(orderByWindow);
            Status(row) = "created";
            nNew = nNew + 1;
            mwl_log('INFO', ['record=%s version=%s order=%d windows=%d ' ...
                'whiteness=%.3f consistency=%.3f stability=%.3f elapsed=%.1fmin'], ...
                fname, versionName, modelOrder, numel(orderByWindow), ...
                whitenessPassMean, consistencyMean, stabilityMean, toc(t0)/60);
        catch ME
            Status(row) = "failed";
            nFail = nFail + 1;
            mwl_log('ERROR', 'record=%s version=%s where=%s msg=%s', ...
                fname, versionName, mwl_err_where(ME), ME.message);
        end
    end
end

T = table(Subject, Condition, Label, FileName, Version, ModelOrder, NumWindows, CacheFile, Status);
indexFile = fullfile(cfg.resultsDir, sprintf('sift_mvar_index_%s.csv', cfg.siftTag));
writetable(T, indexFile);
mwl_log('INFO', 'SIFT MVAR summary created=%d cached=%d failed=%d index=%s elapsed=%.1fmin', ...
    nNew, nCached, nFail, indexFile, toc(t0)/60);
if nFail > 0
    error('step13:failed', '%d SIFT MVAR fit(s) failed. See the log and index CSV.', nFail);
end
mwl_log('INFO', 'STEP 13 DONE');
end

function [Subject,Label,Condition,FileName,Version,CacheFile,Status] = ...
    set_row(Subject,Label,Condition,FileName,Version,CacheFile,Status,row,M,i,versionName,status,fileName)
Subject(row) = M.Subject(i);
Label(row) = M.Label(i);
Condition(row) = string(M.Condition(i));
FileName(row) = string(M.FileName(i));
Version(row) = string(versionName);
CacheFile(row) = string(fileName);
Status(row) = string(status);
end
