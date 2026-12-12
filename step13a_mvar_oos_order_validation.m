function step13a_mvar_oos_order_validation()
% Step 13a: pilot diagnostic for Group Lasso ADMM model-order selection.
% Uses two subjects, both conditions and preprocessing versions A/B.
% Nine evenly spaced 6 s windows are evaluated with a chronological 80/20
% train/test split. Candidate orders are 1:3. This does not alter Step13's
% paper-track AIC procedure or the final SIFT model-fitting configuration.

cfg = setup_project(true);
mwl_log('INIT','step13a_mvar_oos');
if numel(cfg.siftSubjectSubset) ~= 2
    error('step13a:pilotOnly', ...
        'This diagnostic is pilot-only. Set MWL_SIFT_SUBJECTS to exactly two subjects, e.g. 1,2.');
end
if ~strcmpi(cfg.siftAlgorithm,'Group Lasso (ADMM)')
    error('step13a:algorithmConfig', ...
        'Set MWL_SIFT_ALGORITHM to Group Lasso (ADMM) before running this ADMM diagnostic.');
end
if ~isequal(cfg.siftMorderRange,[1 3])
    error('step13a:orderConfig', ...
        'Set MWL_SIFT_MORDER_MAX to 3; this pilot compares candidate orders 1:3.');
end
if ~strcmpi(cfg.siftDetrendMethod,'linear') || ...
        ~any(strcmpi(cfg.siftNormalizeMethods,'time'))
    error('step13a:preprocessConfig', ...
        'OOS validation currently requires SIFT time normalization and linear detrending.');
end

required = {'admm_gl','hlp_mkVarPredMatrix','blkdiageye','hlp_vec'};
for k = 1:numel(required)
    if isempty(which(required{k}))
        error('step13a:noSIFT','Required SIFT function not found: %s.',required{k});
    end
end

summaryFile = fullfile(cfg.resultsDir,sprintf('preproc_summary_%s.csv',cfg.tag));
mwl_require_file(summaryFile,'step3_preprocess');
M = readtable(summaryFile);
M = mwl_normalize_preproc_summary(M,summaryFile);
M = M(ismember(M.Subject,cfg.siftSubjectSubset),:);
expectedRecordings = numel(cfg.siftSubjectSubset)*numel(cfg.conds);
if height(M) ~= expectedRecordings || ...
        numel(unique(M.Subject)) ~= numel(cfg.siftSubjectSubset) || ...
        numel(unique(string(M.Subject)+"_"+string(M.Condition))) ~= expectedRecordings || ...
        numel(unique(string(M.FileName))) ~= expectedRecordings || ...
        any(~ismember(string(M.Condition),string(cfg.conds))) || ...
        any(M.Label ~= double(string(M.Condition)=="hi"))
    error('step13a:recordingIndex', ...
        'Expected exactly two subjects with one lo and one hi recording each.');
end

windowSamples = round(cfg.siftWindowLengthSec*cfg.fs);
stepSamples = round(cfg.siftWindowStepSec*cfg.fs);
nAllWindows = floor((cfg.nSamples-windowSamples)/stepSamples)+1;
if nAllWindows ~= 37
    error('step13a:windowCount','Expected 37 windows; computed %d.',nAllWindows);
end
nSelectedWindows = 9;
windowIndices = unique(round(linspace(1,nAllWindows,nSelectedWindows)));
if numel(windowIndices) ~= nSelectedWindows || ...
        any(diff(windowIndices)*stepSamples < windowSamples)
    error('step13a:windowSpacing','Selected pilot windows must be unique and non-overlapping.');
end
candidateOrders = cfg.siftMorderRange(1):cfg.siftMorderRange(2);
trainFraction = 0.80;
nTrain = floor(trainFraction*windowSamples);
nTest = windowSamples-nTrain;
versions = {'A','B'};

mwl_log('INFO',['Pilot ADMM OOS: subjects=%s windows=%s orders=%s ' ...
    'train=%d test=%d; train-only normalization/detrend; no taper'], ...
    strjoin(string(cfg.siftSubjectSubset),','), ...
    mat2str(windowIndices),mat2str(candidateOrders),nTrain,nTest);

nRows = height(M)*numel(versions)*numel(windowIndices)*numel(candidateOrders);
Subject = zeros(nRows,1);
Label = zeros(nRows,1);
Condition = strings(nRows,1);
FileName = strings(nRows,1);
PreprocCacheDatenum = nan(nRows,1);
SiftConfigTag = strings(nRows,1);
Version = strings(nRows,1);
WindowIndex = zeros(nRows,1);
WindowStartSample = zeros(nRows,1);
ModelOrder = zeros(nRows,1);
TrainSamples = zeros(nRows,1);
TrainRegressionTimePoints = zeros(nRows,1);
TrainParameterToTimeSampleRatio = nan(nRows,1);
TestSamples = zeros(nRows,1);
Lambda = nan(nRows,1);
Rho = ones(nRows,1);
Alpha = 1.7*ones(nRows,1);
MaxIterations = 1000*ones(nRows,1);
AbsoluteTolerance = 1e-4*ones(nRows,1);
RelativeTolerance = 1e-2*ones(nRows,1);
NonzeroDirectedGroups = nan(nRows,1);
SpectralRadius = nan(nRows,1);
Stable = false(nRows,1);
SolverAttempted = false(nRows,1);
ADMMIterations = zeros(nRows,1);
ADMMConverged = false(nRows,1);
PrimalResidual = nan(nRows,1);
PrimalTolerance = nan(nRows,1);
DualResidual = nan(nRows,1);
DualTolerance = nan(nRows,1);
TestNRMSE = nan(nRows,1);
BaselineNRMSE = nan(nRows,1);
RelativeImprovement = nan(nRows,1);
Status = strings(nRows,1);
ErrorMessage = strings(nRows,1);
row = 0;
nFail = 0;
nUnstable = 0;
t0 = tic;

for i = 1:height(M)
    fname = char(string(M.FileName(i)));
    preFile = fullfile(cfg.cacheDir,[erase(fname,'.txt') '.mat']);
    mwl_require_file(preFile,'step3_preprocess');
    preprocSource = dir(preFile);
    if isempty(preprocSource)
        error('step13a:preprocCache','Preprocessing cache disappeared before read: %s',preFile);
    end
    D = load(preFile,'dataA','dataB');
    if ~isfield(D,'dataA') || ~isfield(D,'dataB')
        error('step13a:preprocCache','Preprocessing cache for %s lacks dataA/dataB.',fname);
    end

    for vi = 1:numel(versions)
        versionName = versions{vi};
        if strcmp(versionName,'A')
            X = double(D.dataA);
        else
            X = double(D.dataB);
        end
        if ~isequal(size(X),[cfg.nChannels cfg.nSamples]) || any(~isfinite(X(:)))
            error('step13a:preprocShape', ...
                'Invalid %s/%s preprocessing data dimensions or values.',fname,versionName);
        end

        for wi = 1:numel(windowIndices)
            windowIndex = windowIndices(wi);
            startSample = 1+(windowIndex-1)*stepSamples;
            rawWindow = X(:,startSample:startSample+windowSamples-1);
            trainRaw = rawWindow(:,1:nTrain);
            testRaw = rawWindow(:,nTrain+1:end);
            prepError = "";
            try
                [trainData,testData] = mwl_mvar_oos_prepare(trainRaw,testRaw);
            catch ME
                prepError = string(ME.message);
            end

            for oi = 1:numel(candidateOrders)
                p = candidateOrders(oi);
                row = row+1;
                Subject(row) = M.Subject(i);
                Label(row) = M.Label(i);
                Condition(row) = string(M.Condition(i));
                FileName(row) = string(fname);
                PreprocCacheDatenum(row) = preprocSource.datenum;
                SiftConfigTag(row) = string(cfg.siftTag);
                Version(row) = string(versionName);
                WindowIndex(row) = windowIndex;
                WindowStartSample(row) = startSample;
                ModelOrder(row) = p;
                TrainSamples(row) = nTrain;
                TrainRegressionTimePoints(row) = nTrain-p;
                TrainParameterToTimeSampleRatio(row) = ...
                    cfg.nChannels^2*p/(nTrain-p);
                TestSamples(row) = nTest;
                Status(row) = "pending";
                if strlength(prepError) > 0
                    Status(row) = "failed";
                    ErrorMessage(row) = "OOS preprocessing failed: " + prepError;
                    nFail = nFail+1;
                    mwl_log('ERROR','record=%s version=%s window=%d order=%d preprocessing: %s', ...
                        fname,versionName,windowIndex,p,prepError);
                    continue
                end

                try
                    lambda = mwl_mvar_admm_lambda(trainData,p,cfg.nChannels);
                    Lambda(row) = lambda;
                    % Match SIFT mvar_glADMM's design matrix, group layout and
                    % coefficient reconstruction, but call admm_gl directly
                    % to retain primal/dual convergence diagnostics.
                    [Xpred,Y] = hlp_mkVarPredMatrix( ...
                        reshape(trainData,cfg.nChannels,nTrain,1),p);
                    A = blkdiageye(sparse(Xpred),cfg.nChannels);
                    b = hlp_vec(Y);
                    blocks = p*ones(1,cfg.nChannels^2);
                    blockSize = [nTrain-p,p*cfg.nChannels];
                    SolverAttempted(row) = true;
                    [z,~,history] = admm_gl('A',A,'y',b,'blks',blocks, ...
                        'lambda',lambda,'rho',Rho(row),'alpha',Alpha(row), ...
                        'max_iter',MaxIterations(row),'abstol',AbsoluteTolerance(row), ...
                        'reltol',RelativeTolerance(row),'rho_update',false, ...
                        'lambda_update',false,'designMatrixBlockSize',blockSize, ...
                        'arg_direct',true);
                    lastIter = find(isfinite(history.r_norm),1,'last');
                    if isempty(lastIter)
                        error('SIFT ADMM returned no convergence diagnostics.');
                    end
                    ADMMIterations(row) = lastIter;
                    PrimalResidual(row) = history.r_norm(lastIter);
                    PrimalTolerance(row) = history.eps_pri(lastIter);
                    DualResidual(row) = history.s_norm(lastIter);
                    DualTolerance(row) = history.eps_dual(lastIter);
                    ADMMConverged(row) = ...
                        PrimalResidual(row) < PrimalTolerance(row) && ...
                        DualResidual(row) < DualTolerance(row);
                    if ~ADMMConverged(row)
                        error('SIFT ADMM did not converge within %d iterations.',lastIter);
                    end
                    ARlags = zeros(p,cfg.nChannels,cfg.nChannels);
                    ARlags(:) = z;
                    AR = reshape(permute(full(ARlags),[3 2 1]), ...
                        [cfg.nChannels cfg.nChannels*p]);
                    if ~isequal(size(AR),[cfg.nChannels cfg.nChannels*p]) || ...
                            any(~isfinite(AR(:)))
                        error('SIFT ADMM returned invalid VAR coefficients.');
                    end
                    SpectralRadius(row) = mwl_mvar_spectral_radius(AR);
                    Stable(row) = SpectralRadius(row) < 1;
                    if ~Stable(row)
                        Status(row) = "unstable";
                        ErrorMessage(row) = "Companion-matrix spectral radius is >= 1; OOS score skipped.";
                        nUnstable = nUnstable+1;
                        continue
                    end
                    score = mwl_mvar_oos_score(AR,trainData,testData);
                    A3 = reshape(double(AR),cfg.nChannels,cfg.nChannels,p);
                    groupNorm = sqrt(sum(A3.^2,3));
                    edgeMask = ~eye(cfg.nChannels);
                    threshold = max(groupNorm(:))*1e-8;
                    nEdges = sum(groupNorm(edgeMask)>threshold);

                    NonzeroDirectedGroups(row) = nEdges;
                    TestNRMSE(row) = score.testNRMSE;
                    BaselineNRMSE(row) = score.baselineNRMSE;
                    RelativeImprovement(row) = score.relativeImprovement;
                    Status(row) = "created";
                catch ME
                    Status(row) = "failed";
                    ErrorMessage(row) = string(ME.message);
                    nFail = nFail+1;
                    mwl_log('ERROR','record=%s version=%s window=%d order=%d: %s', ...
                        fname,versionName,windowIndex,p,ME.message);
                end
            end
        end
    end
end

T = table(Subject,Label,Condition,FileName,PreprocCacheDatenum,SiftConfigTag, ...
    Version,WindowIndex,WindowStartSample, ...
    ModelOrder,TrainSamples,TrainRegressionTimePoints,TrainParameterToTimeSampleRatio, ...
    TestSamples,Lambda,Rho,Alpha,MaxIterations, ...
    AbsoluteTolerance,RelativeTolerance,NonzeroDirectedGroups, ...
    SpectralRadius,Stable,SolverAttempted,ADMMIterations,ADMMConverged,PrimalResidual,PrimalTolerance, ...
    DualResidual,DualTolerance,TestNRMSE,BaselineNRMSE, ...
    RelativeImprovement,Status,ErrorMessage);
subsetToken = strjoin(string(cfg.siftSubjectSubset),'-');
algorithmToken = regexprep(char(cfg.siftAlgorithm),'[^A-Za-z0-9_-]','_');
detrendToken = regexprep(char(cfg.siftDetrendMethod),'[^A-Za-z0-9_-]','_');
normalizeToken = regexprep(strjoin(cfg.siftNormalizeMethods,'-'),'[^A-Za-z0-9_-]','_');
pilotConfigToken = sprintf('win%g_step%g_p%d-%d_%s_%s_%s', ...
    cfg.siftWindowLengthSec,cfg.siftWindowStepSec,cfg.siftMorderRange(1), ...
    cfg.siftMorderRange(2),algorithmToken,detrendToken,normalizeToken);
stem = sprintf('mvar_oos_admm_%s_s%s_w%d_%s', ...
    cfg.tag,subsetToken,numel(windowIndices),pilotConfigToken);
rawFile = fullfile(cfg.resultsDir,[stem '.csv']);
summaryOutFile = fullfile(cfg.resultsDir,[stem '_summary.csv']);
writetable(T,rawFile);

valid = T(T.Status=="created",:);
% Keep a diagnostic summary even when every fit is unstable or fails.
% Counts use all attempted rows; predictive metrics use only scored fits.
[G,gSubject,gOrder,gVersion,gCondition] = findgroups( ...
    T.Subject,T.ModelOrder,T.Version,T.Condition);
NumAttempts = splitapply(@numel,T.Status,G);
NumSolverAttempts = splitapply(@(x)sum(x),double(T.SolverAttempted),G);
NumConverged = splitapply(@(x)sum(x),double(T.ADMMConverged),G);
NumStable = splitapply(@(x)sum(x),double(T.Stable),G);
NumWindowFits = splitapply(@(x)sum(x=="created"),T.Status,G);
NumUnstable = splitapply(@(x)sum(x=="unstable"),T.Status,G);
NumFailed = splitapply(@(x)sum(x=="failed"),T.Status,G);
ConvergenceRate = NumConverged./NumSolverAttempts;
ConvergenceRate(NumSolverAttempts==0) = NaN;
StabilityRate = NumStable./NumConverged;
StabilityRate(NumConverged==0) = NaN;
ScoreRate = NumWindowFits./NumAttempts;

scored = T.Status=="created";
scoreNRMSE = T.TestNRMSE; scoreNRMSE(~scored)=NaN;
scoreMedian = T.TestNRMSE; scoreMedian(~scored)=NaN;
baselineNRMSE = T.BaselineNRMSE; baselineNRMSE(~scored)=NaN;
relativeImprovement = T.RelativeImprovement; relativeImprovement(~scored)=NaN;
nonzeroGroups = T.NonzeroDirectedGroups; nonzeroGroups(~scored)=NaN;
solverIterations = double(T.ADMMIterations); solverIterations(solverIterations<=0)=NaN;
Summary = table(gSubject,gOrder,gVersion,gCondition, ...
    NumAttempts,NumSolverAttempts,NumConverged,NumStable,NumWindowFits,NumUnstable,NumFailed, ...
    ConvergenceRate,StabilityRate,ScoreRate, ...
    splitapply(@(x)mean(x,'omitnan'),scoreNRMSE,G), ...
    splitapply(@(x)median(x,'omitnan'),scoreMedian,G), ...
    splitapply(@(x)mean(x,'omitnan'),baselineNRMSE,G), ...
    splitapply(@(x)mean(x,'omitnan'),relativeImprovement,G), ...
    splitapply(@(x)mean(x,'omitnan'),T.TrainParameterToTimeSampleRatio,G), ...
    splitapply(@(x)mean(x,'omitnan'),T.Lambda,G), ...
    splitapply(@(x)mean(x,'omitnan'),solverIterations,G), ...
    splitapply(@(x)max(x,[],'omitnan'),solverIterations,G), ...
    splitapply(@(x)mean(x,'omitnan'),T.PrimalResidual,G), ...
    splitapply(@(x)mean(x,'omitnan'),T.DualResidual,G), ...
    splitapply(@(x)mean(x,'omitnan'),nonzeroGroups,G), ...
    'VariableNames',{'Subject','ModelOrder','Version','Condition', ...
    'NumAttempts','NumSolverAttempts','NumConverged','NumStable','NumWindowFits', ...
    'NumUnstable','NumFailed','ConvergenceRate','StabilityRate','ScoreRate', ...
    'MeanTestNRMSE','MedianTestNRMSE','MeanBaselineNRMSE', ...
    'MeanRelativeImprovement','MeanTrainParameterToTimeSampleRatio', ...
    'MeanLambda','MeanADMMIterations', ...
    'MaxADMMIterations','MeanPrimalResidual','MeanDualResidual', ...
    'MeanNonzeroDirectedGroups'});
writetable(Summary,summaryOutFile);

mwl_log('INFO',['Step13a finished stable_fits=%d unstable=%d failed=%d ' ...
    'raw=%s summary=%s elapsed=%.1fmin'], ...
    height(valid),nUnstable,nFail,rawFile,summaryOutFile,toc(t0)/60);
if isempty(valid)
    error('step13a:noValidFits', ...
        'No valid ADMM holdout fits were produced. Diagnostic raw/summary files: %s ; %s', ...
        rawFile,summaryOutFile);
end
if nFail > 0
    error('step13a:failedFits','%d ADMM holdout fit(s) failed. See %s.',nFail,rawFile);
end
mwl_log('INFO','STEP 13a DONE');
end

function lambda = mwl_mvar_admm_lambda(trainData,modelOrder,nChannels)
% Reproduce SIFT admm_gl's default 0.1*lambda_max heuristic on training data,
% then pass that value explicitly so every fold's realized lambda is recorded.
data = reshape(double(trainData),nChannels,size(trainData,2),1);
[X,Y] = hlp_mkVarPredMatrix(data,modelOrder);
A = blkdiageye(sparse(X),nChannels);
b = hlp_vec(Y);
Aty = A'*b;
nGroups = nChannels^2;
if mod(numel(Aty),nGroups) ~= 0
    error('step13a:lambdaShape','Unexpected SIFT ADMM group-gradient dimensions.');
end
groupGradient = reshape(full(Aty),numel(Aty)/nGroups,nGroups);
lambdaMax = max(sqrt(sum(abs(groupGradient).^2,1)));
lambda = 0.1*lambdaMax;
if ~isfinite(lambda) || lambda <= 0
    error('step13a:lambdaValue','SIFT ADMM heuristic produced invalid lambda.');
end
end
