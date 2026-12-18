function run_all()
% Run the real STEW baseline and controls.
cfg = setup_project(false);
if ~strcmp(cfg.dataset,'STEW')
    error('run_all:dataset','Use setenv(''MWL_DATASET'',''STEW'') or run_selftest for synthetic data.');
end
if isempty(dir(fullfile(cfg.dataDir,'sub*_*.txt')))
    prepare_data();
end
step2_load_STEW();
if isempty(which('eeglab')) && isempty(dir(fullfile(cfg.eeglabDir,'**','eeglab.m')))
    install_eeglab(cfg.eeglabDir);
end
step1_env_test();
steps = {@step3_preprocess, @step4_features, @step5_classify, ...
         @step6_report, @step7_controls, @step8_confound, @step9_ica1hz};
for i = 1:numel(steps)
    t0 = tic;
    steps{i}();
    fprintf('[run_all] %s finished in %.1f min\n', func2str(steps{i}), toc(t0)/60);
end
T = readtable(fullfile(cfg.resultsDir,sprintf('results_all_%s.csv',cfg.tag)));
fprintf('[run_all] finished | partial configs=%d | results=%s\n', ...
    nnz(T.NValid < cfg.nRep),cfg.resultsDir);
end

function install_eeglab(folder)
% Stage the pinned dependency outside the MATLAB path.
if ~isfolder(folder), mkdir(folder); end
dest = fullfile(folder,'local');
if isfolder(dest)
    error('run_all:incomplete','Check incomplete EEGLAB installation: %s',dest);
end
stage = tempname(folder);
mkdir(stage);
cleanup = onCleanup(@() rmdir(stage,'s'));
previous = pwd;
restore = onCleanup(@() cd(previous));
cd(stage);
fprintf('[run_all] Installing EEGLAB and plugins with Git...\n');
commands = {'git clone --no-checkout https://github.com/sccn/eeglab.git pkg', ...
    'git -C pkg checkout --detach 115e63f5dac284645d3af13f060f09cf181c75a1', ...
    'git -C pkg submodule update --init --recursive'};
for k = 1:numel(commands)
    [status,msg] = system(commands{k});
    if status ~= 0
        cd(previous);
        error('run_all:git','Check Git and internet access or install EEGLAB manually. %s',msg);
    end
end
cd(previous);
clear restore
movefile(fullfile(stage,'pkg'),dest);
end
