function step14_dDTF_extract()
% Step 14: estimate direct DTF from validated SIFT MVAR models.
% Expected output per recording/version: 14 x 14 x 44 frequencies x 37 time windows.
cfg = setup_project(true);
mwl_log('INIT', 'step14');
if isempty(which('pop_est_mvarConnectivity'))
    error('step14:noSIFT', 'SIFT function pop_est_mvarConnectivity not found.');
end

indexFile = fullfile(cfg.resultsDir, sprintf('sift_mvar_index_%s.csv', cfg.siftTag));
mwl_require_file(indexFile, 'step13_mvar_fit_validate');
M = readtable(indexFile);
if any(~ismember(string(M.Status), ["created","cached"]))
    error('step14:invalidMVAR', 'MVAR index contains failed or missing rows. Fix Step13 first.');
end

outDir = fullfile(cfg.resultsDir, sprintf('dDTF_%s', cfg.siftTag));
if ~isfolder(outDir), mkdir(outDir); end
n = height(M);
Subject = M.Subject;
Label = M.Label;
Condition = string(M.Condition);
FileName = string(M.FileName);
Version = string(M.Version);
OutputFile = strings(n,1);
NumWindows = zeros(n,1);
NumFrequencies = zeros(n,1);
Status = strings(n,1);
nNew = 0;
nCached = 0;
nFail = 0;
t0 = tic;

for i = 1:n
    sourceFile = char(string(M.CacheFile(i)));
    [~,base] = fileparts(sourceFile);
    outFile = fullfile(outDir, [base '_dDTF.mat']);
    OutputFile(i) = string(outFile);

    if ~isfile(sourceFile)
        Status(i) = "missing_mvar";
        nFail = nFail + 1;
        mwl_log('ERROR', 'missing MVAR cache: %s', sourceFile);
        continue
    end
    src = dir(sourceFile);

    % Reuse only a complete dDTF cache newer than its MVAR source.
    if isfile(outFile)
        try
            vars = whos('-file', outFile);
            names = {vars.name};
            if ~all(ismember({'dDTF','freqs','windowTimes','mwlDdtfInfo'}, names))
                error('dDTF cache missing required variables');
            end
            dd = vars(strcmp(names, 'dDTF'));
            expectedSize = [cfg.nChannels, cfg.nChannels, numel(cfg.siftFreqs), 37];
            if ~isequal(dd.size, expectedSize)
                error('cached dDTF dimensions do not match expected size');
            end
            C = load(outFile, 'mwlDdtfInfo');
            if ~strcmp(C.mwlDdtfInfo.siftTag, cfg.siftTag) || ...
                    ~strcmp(C.mwlDdtfInfo.method, cfg.siftDdtfMethod) || ...
                    ~isfield(C.mwlDdtfInfo,'absvalsq') || C.mwlDdtfInfo.absvalsq ~= cfg.siftAbsvalsq || ...
                    C.mwlDdtfInfo.subject ~= Subject(i) || ...
                    C.mwlDdtfInfo.label ~= Label(i) || ...
                    ~strcmp(C.mwlDdtfInfo.condition,char(Condition(i))) || ...
                    ~strcmp(C.mwlDdtfInfo.fileName,char(FileName(i))) || ...
                    ~strcmp(C.mwlDdtfInfo.version, char(Version(i))) || ...
                    abs(C.mwlDdtfInfo.sourceSiftDatenum - src.datenum) > 1e-10 || ...
                    C.mwlDdtfInfo.numWindows ~= 37 || ...
                    C.mwlDdtfInfo.numFrequencies ~= numel(cfg.siftFreqs)
                error('stale or incomplete dDTF cache');
            end
            NumWindows(i) = C.mwlDdtfInfo.numWindows;
            NumFrequencies(i) = C.mwlDdtfInfo.numFrequencies;
            Status(i) = "cached";
            nCached = nCached + 1;
            continue
        catch ME
            mwl_log('WARN', 'dDTF cache invalid for %s (%s); rebuilding', base, ME.message);
        end
    end

    try
        S = load(sourceFile, 'EEG', 'mwlSiftInfo');
        if ~isfield(S, 'EEG') || ~isfield(S, 'mwlSiftInfo')
            error('MVAR cache must contain EEG and mwlSiftInfo.');
        end
        if ~strcmp(S.mwlSiftInfo.siftTag,cfg.siftTag) || ...
                S.mwlSiftInfo.subject ~= Subject(i) || ...
                S.mwlSiftInfo.label ~= Label(i) || ...
                ~strcmp(S.mwlSiftInfo.condition,char(Condition(i))) || ...
                ~strcmp(S.mwlSiftInfo.fileName,char(FileName(i))) || ...
                S.mwlSiftInfo.stabilityMean < 1 || ...
                ~strcmp(S.mwlSiftInfo.version,char(Version(i)))
            error('MVAR cache metadata does not match the current index row.');
        end
        EEG = pop_est_mvarConnectivity(S.EEG, 'nogui', ...
            'connmethods', {cfg.siftDdtfMethod}, ...
            'freqs', cfg.siftFreqs, 'absvalsq', cfg.siftAbsvalsq, 'verb', 1);
        if ~isfield(EEG.CAT, 'Conn') || ~isfield(EEG.CAT.Conn, cfg.siftDdtfMethod)
            error('SIFT did not return connectivity measure %s.', cfg.siftDdtfMethod);
        end
        dDTF = EEG.CAT.Conn.(cfg.siftDdtfMethod);
        freqs = EEG.CAT.Conn.freqs;
        windowTimes = EEG.CAT.Conn.erWinCenterTimes;
        expectedSize = [cfg.nChannels, cfg.nChannels, numel(cfg.siftFreqs), 37];
        if ~isequal(size(dDTF), expectedSize)
            error('Expected dDTF size %s, received %s.', ...
                mat2str(expectedSize), mat2str(size(dDTF)));
        end
        if ~isequal(freqs(:)', cfg.siftFreqs(:)') || numel(windowTimes) ~= 37
            error('SIFT frequency vector or sliding-window time vector is inconsistent.');
        end
        if ~isreal(dDTF) || any(~isfinite(dDTF(:)))
            error('dDTF output must be real and finite.');
        end

        mwlDdtfInfo = struct( ...
            'siftTag', cfg.siftTag, ...
            'method', cfg.siftDdtfMethod, ...
            'absvalsq', cfg.siftAbsvalsq, ...
            'subject', Subject(i), ...
            'label', Label(i), ...
            'condition', char(Condition(i)), ...
            'fileName', char(FileName(i)), ...
            'version', char(Version(i)), ...
            'sourceMvarCache', sourceFile, ...
            'sourceSiftDatenum', src.datenum, ...
            'numWindows', size(dDTF,4), ...
            'numFrequencies', size(dDTF,3), ...
            'frequencyRangeHz', [min(freqs) max(freqs)], ...
            'windowLengthSec', cfg.siftWindowLengthSec, ...
            'windowStepSec', cfg.siftWindowStepSec);
        dDTF = single(dDTF);
        save(outFile, 'dDTF', 'freqs', 'windowTimes', 'mwlDdtfInfo', '-v7.3');
        NumWindows(i) = size(dDTF,4);
        NumFrequencies(i) = size(dDTF,3);
        Status(i) = "created";
        nNew = nNew + 1;
        if mod(i,8) == 0 || i == n
            mwl_log('INFO', 'dDTF=%d/%d created=%d cached=%d elapsed=%.1fmin', ...
                i,n,nNew,nCached,toc(t0)/60);
        end
    catch ME
        Status(i) = "failed";
        nFail = nFail + 1;
        mwl_log('ERROR', 'dDTF failed for %s/%s/%s where=%s msg=%s', ...
            FileName(i), Condition(i), Version(i), mwl_err_where(ME), ME.message);
    end
end

T = table(Subject, Label, Condition, FileName, Version, OutputFile, ...
    NumWindows, NumFrequencies, Status);
outIndex = fullfile(cfg.resultsDir, sprintf('dDTF_index_%s.csv', cfg.siftTag));
writetable(T, outIndex);
mwl_log('INFO', 'dDTF summary created=%d cached=%d failed=%d index=%s elapsed=%.1fmin', ...
    nNew,nCached,nFail,outIndex,toc(t0)/60);
if nFail > 0
    error('step14:failed', '%d dDTF extraction(s) failed. See the log and index CSV.', nFail);
end
mwl_log('INFO', 'STEP 14 DONE');
end
