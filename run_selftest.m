function run_selftest()
% End-to-end dry run of steps 2-6 on small synthetic data (12 subjects, 30 s).
% Checks that the code runs; the synthetic results have no scientific meaning.
% Outputs go to results_SYNTH\ and data\SYNTH\ (real results are never touched).
previousDataset = getenv('MWL_DATASET');
setenv('MWL_DATASET', 'SYNTH');
restore = onCleanup(@() setenv('MWL_DATASET', previousDataset));
cfg = setup_project(true);
if ~strcmp(cfg.dataset, 'SYNTH')
    error('selftest:config', 'Synthetic dataset mode is not active. Aborting.');
end

% start from a clean synthetic results folder
if isfolder(cfg.resultsDir) && endsWith(cfg.resultsDir, 'results_SYNTH')
    rmdir(cfg.resultsDir, 's');
end
cfg = setup_project(true);
make_synthetic_data(cfg);

steps = {@step2_load_STEW, @step3_preprocess, @step4_features, ...
         @step5_classify, @step6_report};
t0 = tic;
for i = 1:numel(steps)
    name = func2str(steps{i});
    try
        steps{i}();
    catch ME
        fprintf('[selftest] FAILED in %s: %s\n', name, ME.message);
        rethrow(ME);
    end
end

% positive control: strongly separable classes must be learned well (chance = 50%)
T = readtable(fullfile(cfg.resultsDir, sprintf('results_all_%s.csv', cfg.tag)));
sel = string(T.Ver) == "A" & string(T.Set) == "theta";
meanAcc = mean(T.Acc(sel), 'omitnan');
fprintf('[selftest] sanity: version A, theta set, mean accuracy over models = %.1f%% (expected > 70)\n', meanAcc);
if ~(meanAcc > 70)
    error('selftest:chance', ['Classification sanity check failed (%.1f%%). ' ...
        'Check step4/step5 logs for WARN lines.'], meanAcc);
end
sumFile = fullfile(cfg.resultsDir, sprintf('summary_%s.txt', cfg.tag));
if ~isfile(sumFile)
    error('selftest:summary', 'Summary file was not created: %s', sumFile);
end
fprintf('[selftest] PASSED in %.1f min. Logs: %s\n', toc(t0) / 60, cfg.logDir);
end

function make_synthetic_data(cfg)
% EEG-like channels: red noise + alpha + theta + blink pulses (frontal weights).
if ~isfolder(cfg.dataDir)
    mkdir(cfg.dataDir);
end
rng(7);
n  = cfg.nSamples;
t  = (0:n - 1)' / cfg.fs;
nC = cfg.nChannels;
w  = 0.05 * ones(1, nC);                       % blink weights per channel
w(ismember(cfg.chanNames, {'AF3', 'AF4'})) = 1;
w(ismember(cfg.chanNames, {'F7', 'F8'}))   = 0.6;
w(ismember(cfg.chanNames, {'F3', 'F4'}))   = 0.5;
frontal   = ismember(cfg.chanNames, {'AF3', 'AF4', 'F3', 'F4', 'F7', 'F8'});
posterior = ismember(cfg.chanNames, {'P7', 'P8', 'O1', 'O2'});

for s = 1:cfg.nSubjects
    for c = 1:2
        high = (c == 2);
        X = 5 * filter(1, [1 -0.9], randn(n, nC));              % background
        alphaAmp = (2 + 6 * posterior) * (1 - 0.6 * high);      % hi: less alpha
        thetaAmp = (1 + 5 * frontal) * (1 + 1.5 * high);        % hi: more frontal theta
        X = X + sin(2 * pi * 10 * t + 2 * pi * rand(1, nC)) .* alphaAmp;
        X = X + sin(2 * pi * 6  * t + 2 * pi * rand(1, nC)) .* thetaAmp;
        nBlink = round((0.2 + 0.1 * high) * n / cfg.fs);        % blinks per recording
        for k = 1:nBlink
            t0 = rand * (n / cfg.fs);
            X = X + 120 * exp(-((t - t0) / 0.12) .^ 2) * w;
        end
        X = X + 4200;                                           % DC offset like raw EPOC
        fname = sprintf('sub%02d_%s.txt', s, cfg.conds{c});
        writematrix(X, fullfile(cfg.dataDir, fname), 'Delimiter', 'space');
    end
end
end
