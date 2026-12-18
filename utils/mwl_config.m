function cfg = mwl_config()
% Central project settings. Edit values here only.

% dataset: STEW = real data; SYNTH = synthetic data used by run_selftest.m
cfg.dataset = getenv('MWL_DATASET');
if isempty(cfg.dataset)
    cfg.dataset = 'STEW';
end
if ~ismember(cfg.dataset, {'STEW','SYNTH'})
    error('mwl:config:dataset', 'MWL_DATASET must be STEW or SYNTH.');
end

% paths
cfg.root      = fileparts(fileparts(mfilename('fullpath')));
cfg.eeglabDir = fullfile(cfg.root, 'eeglab');
cfg.dataDir   = fullfile(cfg.root, 'data', cfg.dataset);
if strcmp(cfg.dataset, 'STEW')
    nested = fullfile(cfg.dataDir,'STEW Dataset');
    if ~isempty(dir(fullfile(nested,'sub*_*.txt')))
        if ~isempty(dir(fullfile(cfg.dataDir,'sub*_*.txt')))
            error('mwl:config:duplicateSTEW','Keep recordings in only one folder: %s or %s.',cfg.dataDir,nested);
        end
        cfg.dataDir = nested;
    end
    cfg.resultsDir = fullfile(cfg.root, 'results');
else
    cfg.resultsDir = fullfile(cfg.root, ['results_' cfg.dataset]);
end
cfg.logDir = fullfile(cfg.resultsDir, 'logs');
cfg.figDir = fullfile(cfg.resultsDir, 'figures');

% recordings (STEW): lo = low MWL (label 0), hi = high MWL (label 1)
cfg.fs        = 128;
cfg.nSamples  = 150 * cfg.fs;
cfg.nSubjects = 48;
if strcmp(cfg.dataset, 'SYNTH')
    cfg.nSubjects = 12;
    cfg.nSamples = 30 * cfg.fs;
end
cfg.conds     = {'lo', 'hi'};
cfg.chanNames = {'AF3','F7','F3','FC5','T7','P7','O1','O2','P8','T8','FC6','F4','F8','AF4'};
cfg.nChannels = numel(cfg.chanNames);

% preprocessing
cfg.filterHz  = [0.5 45];            % FIR band-pass (Hz)
cfg.useASR    = false;               % false keeps eye blinks in version A
cfg.asrBurst  = 20;                  % ASR burst criterion (used if useASR)
cfg.nIC       = cfg.nChannels - 1;   % common average reference lowers rank by 1
cfg.eyeThresh = 0.5;                 % ICLabel P(Eye) threshold for removal
cfg.seed      = 1;
cfg.icaHighpassHz = 1;               % high-pass of the ICA fit copy in step9 (1-2 Hz is common)
cfg.tag       = sprintf('asr%d_eye%03d', cfg.useASR, round(100 * cfg.eyeThresh));
cfg.cacheDir  = fullfile(cfg.resultsDir, ['preproc_' cfg.tag]);

% features (DWT db4, 4 levels: A4=delta, D4=theta, D3=alpha, D2=beta, D1=gamma)
cfg.bandNames   = {'delta','theta','alpha','beta','gamma'};
cfg.bandEdgesHz = [2 4; 4 8; 8 13; 13 32; 32 45];   % PSD integration bands
cfg.featNames   = {'mean','std','var','kurt','skew','hjAct','hjMob','hjComp', ...
                   'specEnt','diffEnt','psd'};
cfg.nFeat       = numel(cfg.featNames);
cfg.welchWin    = 256;               % Welch window (samples)
cfg.welchOvlp   = 128;               % Welch overlap (samples)

% SIFT / connectivity (paper dDTF settings; model-order range and taper are explicit assumptions)
cfg.siftWindowLengthSec = 6;
cfg.siftWindowStepSec   = 4;
cfg.siftMorderRange     = [1 20];       % search range; final order selected by AIC per SIFT windows
morderMaxEnv = getenv('MWL_SIFT_MORDER_MAX');
if ~isempty(morderMaxEnv)
    requestedMax = str2double(morderMaxEnv);
    if ~isfinite(requestedMax) || requestedMax < cfg.siftMorderRange(1) || ...
            requestedMax ~= round(requestedMax)
        error('mwl:config:siftOrderRange', ...
            'MWL_SIFT_MORDER_MAX must be an integer >= %d.',cfg.siftMorderRange(1));
    end
    cfg.siftMorderRange(2) = requestedMax;
end
cfg.siftOrderCriterion  = 'aic';
cfg.siftAlgorithm       = getenv('MWL_SIFT_ALGORITHM');
if isempty(cfg.siftAlgorithm)
    cfg.siftAlgorithm = 'Vieira-Morf';  % paper-track assumption; see SIFT notes for regularized alternative
end
cfg.siftTaper           = 'hamming';
cfg.siftDetrendMethod   = 'linear';
cfg.siftNormalizeMethods = {'time','ensemble'};
cfg.siftDowndate        = strcmpi(cfg.siftAlgorithm,'Vieira-Morf');
cfg.siftDdtfMethod      = 'dDTF';       % distinct from dDTF08
cfg.siftAbsvalsq        = true;        % squared modulus in SIFT connectivity output
cfg.siftFreqs           = 2:45;
normTag = strjoin(cfg.siftNormalizeMethods,'-');
cfg.siftTag = sprintf('%s_win%g_step%g_p%d-%d_%s_%s_%s_%s_%s_down%d_%s_abs%d_%g-%gHz', ...
    cfg.tag, cfg.siftWindowLengthSec, cfg.siftWindowStepSec, ...
    cfg.siftMorderRange(1), cfg.siftMorderRange(2), ...
    cfg.siftAlgorithm, cfg.siftOrderCriterion, cfg.siftTaper, ...
    cfg.siftDetrendMethod, normTag, cfg.siftDowndate, ...
    cfg.siftDdtfMethod, cfg.siftAbsvalsq, min(cfg.siftFreqs), max(cfg.siftFreqs));
cfg.siftSubjectSubset = [];
subsetEnv = strtrim(getenv('MWL_SIFT_SUBJECTS'));
if ~isempty(subsetEnv)
    requestedSubjects = str2double(strsplit(subsetEnv,','));
    if isempty(requestedSubjects) || any(~isfinite(requestedSubjects)) || ...
            any(requestedSubjects ~= round(requestedSubjects)) || ...
            any(requestedSubjects < 1 | requestedSubjects > cfg.nSubjects) || ...
            numel(unique(requestedSubjects)) ~= numel(requestedSubjects)
        error('mwl:config:siftSubjects', ...
            'MWL_SIFT_SUBJECTS must be a comma-separated list of unique valid subject IDs.');
    end
    cfg.siftSubjectSubset = requestedSubjects(:)';
    subsetTag = strjoin(string(cfg.siftSubjectSubset),'-');
    cfg.siftTag = sprintf('%s_smoke_s%s',cfg.siftTag,subsetTag);
end
cfg.siftDir = fullfile(cfg.resultsDir, ['sift_' cfg.siftTag]);

% classification
cfg.models = {'SVM','NN','DT','KNN','LDA','EL','NB'};
cfg.nFold  = 7;                      % subject-wise folds
cfg.nRep   = 5;                      % repeats of the k-fold split
cfg.topK   = 150;                    % size of the top-K feature set

if strcmp(cfg.dataset, 'SYNTH')
    cfg.nFold = 4;
    cfg.nRep = 2;
end
end
