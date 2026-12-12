function step13_connectivity_windows()
% Step 13: create the paper's outer 6 s / 4 s overlapping windows for each STEW recording.
% Each recording produces 37 windows (14 channels x 768 samples x 37 windows).
% Both preprocessed versions A and B are retained; this step does not fit an MVAR model.
cfg = setup_project(false);
mwl_log('INIT', 'step13');
t0 = tic;

sumFile = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
mwl_require_file(sumFile, 'step3_preprocess');
M = readtable(sumFile);
winSec = 6;
stepSec = 4;
winN = round(winSec * cfg.fs);
stepN = round(stepSec * cfg.fs);
expectedWindows = floor((cfg.nSamples - winN) / stepN) + 1;
if expectedWindows ~= 37
    error('step13:config', 'Expected 37 windows for 150 s at 6 s / 4 s; got %d.', expectedWindows);
end

winDir = fullfile(cfg.resultsDir, sprintf('conn_windows_%s', cfg.tag));
if ~isfolder(winDir), mkdir(winDir); end
n = height(M);
Subject = zeros(n, 1);
Label = zeros(n, 1);
FileName = strings(n, 1);
WindowFile = strings(n, 1);
NumWindows = zeros(n, 1);
WindowSamples = zeros(n, 1);
StepSamples = zeros(n, 1);
Status = strings(n, 1);
nNew = 0;
nCached = 0;
nFail = 0;

mwl_log('INFO', 'recordings=%d window=%gs (%d samples) step=%gs (%d samples) expected=%d', ...
    n, winSec, winN, stepSec, stepN, expectedWindows);

for i = 1:n
    fname = char(string(M.FileName(i)));
    Subject(i) = M.Subject(i);
    Label(i) = M.Label(i);
    FileName(i) = string(fname);
    preFile = fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']);
    outFile = fullfile(winDir, [erase(fname, '.txt') '_windows.mat']);
    WindowFile(i) = string(outFile);
    WindowSamples(i) = winN;
    StepSamples(i) = stepN;

    if ~isfile(preFile)
        Status(i) = "missing_preproc";
        nFail = nFail + 1;
        mwl_log('ERROR', 'file=%s missing preprocessing cache: %s', fname, preFile);
        continue
    end

    % Reuse only a complete cache that is newer than its preprocessing source.
    if isfile(outFile)
        try
            src = dir(preFile);
            dst = dir(outFile);
            vars = whos('-file', outFile);
            names = {vars.name};
            required = {'windowsA', 'windowsB', 'starts', 'subject', 'label', ...
                'fileName', 'winSec', 'stepSec', 'fs'};
            if ~all(ismember(required, names)) || dst.datenum < src.datenum
                error('incomplete or stale window cache');
            end
            a = vars(strcmp(names, 'windowsA'));
            b = vars(strcmp(names, 'windowsB'));
            expectedSize = [cfg.nChannels, winN, expectedWindows];
            if ~isequal(a.size, expectedSize) || ~isequal(b.size, expectedSize)
                error('cached window dimensions do not match expected size');
            end
            C = load(outFile, 'starts', 'subject', 'label', 'fileName', 'winSec', 'stepSec', 'fs');
            if numel(C.starts) ~= expectedWindows || C.subject ~= M.Subject(i) || ...
                    C.label ~= M.Label(i) || string(C.fileName) ~= string(fname) || ...
                    C.winSec ~= winSec || C.stepSec ~= stepSec || C.fs ~= cfg.fs
                error('cached window metadata mismatch');
            end
            NumWindows(i) = expectedWindows;
            Status(i) = "cached";
            nCached = nCached + 1;
            continue
        catch ME
            mwl_log('WARN', 'file=%s window cache invalid (%s); rebuilding', fname, ME.message);
        end
    end

    try
        D = load(preFile, 'dataA', 'dataB');
        A = single(D.dataA);
        B = single(D.dataB);
        if size(A, 1) ~= cfg.nChannels || ~isequal(size(A), size(B)) || ...
                size(A, 2) ~= cfg.nSamples
            error('preprocessed arrays must both be %d x %d', cfg.nChannels, cfg.nSamples);
        end
        [windowsA, starts] = mwl_segment_windows(A, cfg.fs, winSec, stepSec);
        [windowsB, startsB] = mwl_segment_windows(B, cfg.fs, winSec, stepSec);
        if ~isequal(starts, startsB) || size(windowsA, 3) ~= expectedWindows || ...
                size(windowsB, 3) ~= expectedWindows
            error('window segmentation returned inconsistent starts or window count');
        end
        subject = M.Subject(i);
        label = M.Label(i);
        fileName = fname;
        fs = cfg.fs;
        save(outFile, 'windowsA', 'windowsB', 'starts', 'subject', 'label', ...
            'fileName', 'winSec', 'stepSec', 'fs', '-v7.3');
        NumWindows(i) = expectedWindows;
        Status(i) = "created";
        nNew = nNew + 1;
        if mod(i, 8) == 0 || i == n
            mwl_log('INFO', 'recording=%d/%d created=%d cached=%d elapsed=%.1fmin', ...
                i, n, nNew, nCached, toc(t0) / 60);
        end
    catch ME
        Status(i) = "failed";
        nFail = nFail + 1;
        mwl_log('ERROR', 'file=%s windowing failed where=%s msg=%s', ...
            fname, mwl_err_where(ME), ME.message);
    end
end

T = table(Subject, Label, FileName, WindowFile, NumWindows, WindowSamples, StepSamples, Status);
indexFile = fullfile(cfg.resultsDir, sprintf('connectivity_windows_index_%s.csv', cfg.tag));
writetable(T, indexFile);
mwl_log('INFO', 'windowing summary created=%d cached=%d failed=%d index=%s sec=%.1f', ...
    nNew, nCached, nFail, indexFile, toc(t0));
if nFail > 0
    error('step13:failed', '%d recording(s) failed window generation. See the log.', nFail);
end
mwl_log('INFO', 'STEP 13 DONE');
end
