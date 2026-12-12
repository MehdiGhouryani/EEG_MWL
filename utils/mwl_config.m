function cfg = mwl_config()
% Central project settings. Edit values here only.
cfg.dataset = getenv('MWL_DATASET');
if isempty(cfg.dataset), cfg.dataset = 'STEW'; end

cfg.root      = fileparts(fileparts(mfilename('fullpath')));
cfg.eeglabDir = fullfile(cfg.root, 'eeglab');
cfg.dataDir   = fullfile(cfg.root, 'data', cfg.dataset);
if strcmp(cfg.dataset, 'STEW')
    cfg.resultsDir = fullfile(cfg.root, 'results');
else
    cfg.resultsDir = fullfile(cfg.root, ['results_' cfg.dataset]);
end
cfg.logDir = fullfile(cfg.resultsDir, 'logs');
cfg.figDir = fullfile(cfg.resultsDir, 'figures');

cfg.fs        = 128;
cfg.nSamples  = 150 * cfg.fs;
cfg.nSubjects = 48;
cfg.conds     = {'lo', 'hi'};
cfg.chanNames = {'AF3','F7','F3','FC5','T7','P7','O1','O2','P8','T8','FC6','F4','F8','AF4'};
cfg.nChannels = numel(cfg.chanNames);

cfg.filterHz  = [0.5 45];
cfg.useASR    = false;
cfg.asrBurst  = 20;
cfg.nIC       = cfg.nChannels - 1;
cfg.eyeThresh = 0.5;
cfg.seed      = 1;
cfg.icaHighpassHz = 1;
cfg.tag       = sprintf('asr%d_eye%03d', cfg.useASR, round(100 * cfg.eyeThresh));
cfg.cacheDir  = fullfile(cfg.resultsDir, ['preproc_' cfg.tag]);

cfg.bandNames   = {'delta','theta','alpha','beta','gamma'};
cfg.bandEdgesHz = [2 4; 4 8; 8 13; 13 32; 32 45];
cfg.featNames   = {'mean','std','var','kurt','skew','hjAct','hjMob','hjComp', ...
                   'specEnt','diffEnt','psd'};
cfg.nFeat       = numel(cfg.featNames);
cfg.welchWin    = 256;
cfg.welchOvlp   = 128;

cfg.models = {'SVM','NN','DT','KNN','LDA','EL','NB'};
cfg.nFold  = 7;
cfg.nRep   = 5;
cfg.topK   = 150;

if strcmp(cfg.dataset, 'SYNTH')
    cfg.nSubjects = 12;
    cfg.nSamples  = 30 * cfg.fs;
    cfg.nFold     = 4;
    cfg.nRep      = 2;
end
end
