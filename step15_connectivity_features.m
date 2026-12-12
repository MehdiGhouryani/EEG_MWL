function step15_connectivity_features()
% Step 15: convert dDTF spectra into five band-specific directed-connectivity features.
% One row = one 6 s SIFT sliding window; each band has 14 x 14 row/column channel edges.
% Frequency aggregation is the mean dDTF across bins in the specified band (explicit assumption).
cfg = setup_project(false);
mwl_log('INIT', 'step15');

indexFile = fullfile(cfg.resultsDir, sprintf('dDTF_index_%s.csv', cfg.siftTag));
mwl_require_file(indexFile, 'step14_dDTF_extract');
M = readtable(indexFile);
if any(~ismember(string(M.Status), ["created","cached"]))
    error('step15:invalidInput', 'dDTF index contains failed or missing rows. Fix Step14 first.');
end

nCh = cfg.nChannels;
nEdges = nCh * nCh;
nBands = numel(cfg.bandNames);
nWindowsExpected = 37;
nFeatures = nEdges * nBands;
[sourceIndex, columnIndex] = ndgrid(1:nCh, 1:nCh);
edgeMap = table(sourceIndex(:), columnIndex(:), ...
    string(cfg.chanNames(sourceIndex(:))), string(cfg.chanNames(columnIndex(:))), ...
    sourceIndex(:) == columnIndex(:), ...
    'VariableNames', {'RowChannelIndex','ColumnChannelIndex', ...
    'RowChannel','ColumnChannel','IsDiagonal'});
featureNames = strings(1, nFeatures);
for b = 1:nBands
    for e = 1:nEdges
        featureNames((b-1)*nEdges + e) = sprintf('%s_row%s_col%s', ...
            cfg.bandNames{b}, cfg.chanNames{sourceIndex(e)}, cfg.chanNames{columnIndex(e)});
    end
end

outDir = fullfile(cfg.resultsDir, sprintf('connectivity_features_%s', cfg.siftTag));
if ~isfolder(outDir), mkdir(outDir); end
n = height(M);
Subject = M.Subject;
Label = M.Label;
Condition = string(M.Condition);
FileName = string(M.FileName);
Version = string(M.Version);
OutputFile = strings(n,1);
NumWindows = zeros(n,1);
NumFeatures = zeros(n,1);
Status = strings(n,1);
nNew = 0;
nCached = 0;
nFail = 0;
t0 = tic;

for i = 1:n
    sourceFile = char(string(M.OutputFile(i)));
    [~,base] = fileparts(sourceFile);
    outFile = fullfile(outDir, [base '_features.mat']);
    OutputFile(i) = string(outFile);
    if ~isfile(sourceFile)
        Status(i) = "missing_dDTF";
        nFail = nFail + 1;
        mwl_log('ERROR', 'missing dDTF cache: %s', sourceFile);
        continue
    end
    src = dir(sourceFile);

    % Reuse only a complete feature cache newer than the dDTF source.
    if isfile(outFile)
        try
            vars = whos('-file', outFile);
            names = {vars.name};
            if ~all(ismember({'Xconn','Xstat','windowMeta','edgeMap','featureNamesConn', ...
                    'featureNamesStat','mwlConnectivityInfo'}, names))
                error('connectivity feature cache missing required variables');
            end
            xc = vars(strcmp(names, 'Xconn'));
            xs = vars(strcmp(names, 'Xstat'));
            if ~isequal(xc.size, [nWindowsExpected, nFeatures]) || ...
                    ~isequal(xs.size, [nWindowsExpected, nBands*nCh*cfg.nFeat])
                error('cached Xconn/Xstat dimensions do not match expected size');
            end
            C = load(outFile, 'mwlConnectivityInfo');
            if ~isfield(C.mwlConnectivityInfo,'absvalsq') || ...
                    C.mwlConnectivityInfo.absvalsq ~= cfg.siftAbsvalsq || ...
                    ~strcmp(C.mwlConnectivityInfo.siftTag, cfg.siftTag) || ...
                    ~strcmp(C.mwlConnectivityInfo.method, cfg.siftDdtfMethod) || ...
                    C.mwlConnectivityInfo.subject ~= Subject(i) || ...
                    C.mwlConnectivityInfo.label ~= Label(i) || ...
                    ~strcmp(C.mwlConnectivityInfo.condition,char(Condition(i))) || ...
                    ~strcmp(C.mwlConnectivityInfo.fileName, char(FileName(i))) || ...
                    ~strcmp(C.mwlConnectivityInfo.version, char(Version(i))) || ...
                    abs(C.mwlConnectivityInfo.sourceDdtfDatenum - src.datenum) > 1e-10 || ...
                    C.mwlConnectivityInfo.numWindows ~= nWindowsExpected || ...
                    C.mwlConnectivityInfo.numConnFeatures ~= nFeatures || ...
                    C.mwlConnectivityInfo.numStatFeatures ~= nBands*nCh*cfg.nFeat || ...
                    C.mwlConnectivityInfo.numFeatures ~= nFeatures + nBands*nCh*cfg.nFeat
                error('stale or incomplete connectivity feature cache');
            end
            NumWindows(i) = C.mwlConnectivityInfo.numWindows;
            NumFeatures(i) = C.mwlConnectivityInfo.numFeatures;
            Status(i) = "cached";
            nCached = nCached + 1;
            continue
        catch ME
            mwl_log('WARN', 'connectivity feature cache invalid for %s (%s); rebuilding', ...
                base, ME.message);
        end
    end

    try
        D = load(sourceFile, 'dDTF','freqs','windowTimes','mwlDdtfInfo');
        if ~all(isfield(D,{'dDTF','freqs','windowTimes','mwlDdtfInfo'}))
            error('dDTF cache must contain dDTF, freqs, windowTimes and mwlDdtfInfo.');
        end
        if ~strcmp(D.mwlDdtfInfo.siftTag,cfg.siftTag) || ...
                ~strcmp(D.mwlDdtfInfo.method,cfg.siftDdtfMethod) || ...
                D.mwlDdtfInfo.absvalsq ~= cfg.siftAbsvalsq || ...
                D.mwlDdtfInfo.subject ~= Subject(i) || ...
                D.mwlDdtfInfo.label ~= Label(i) || ...
                ~strcmp(D.mwlDdtfInfo.condition,char(Condition(i))) || ...
                ~strcmp(D.mwlDdtfInfo.fileName,char(FileName(i))) || ...
                ~strcmp(D.mwlDdtfInfo.version,char(Version(i)))
            error('dDTF cache metadata does not match the current feature-index row.');
        end
        expectedSize = [nCh, nCh, numel(cfg.siftFreqs), nWindowsExpected];
        if ~isequal(size(D.dDTF), expectedSize)
            error('Expected dDTF dimensions %s, received %s.', ...
                mat2str(expectedSize), mat2str(size(D.dDTF)));
        end
        if ~isequal(D.freqs(:)', cfg.siftFreqs(:)') || numel(D.windowTimes) ~= nWindowsExpected
            error('Frequency vector or window-time vector does not match the SIFT configuration.');
        end
        if ~isreal(D.dDTF) || any(~isfinite(D.dDTF(:)))
            error('dDTF must be real and finite.');
        end

        % Match the SIFT MVAR window centers with the same 6 s / 4 s
        % segments for the v7 statistical + PSD feature calculation.
        winSamples = round(cfg.siftWindowLengthSec * cfg.fs);
        stepSamples = round(cfg.siftWindowStepSec * cfg.fs);
        starts = 1:stepSamples:(cfg.nSamples - winSamples + 1);
        if numel(starts) ~= nWindowsExpected
            error('Expected %d analysis windows, found %d.', nWindowsExpected, numel(starts));
        end
        expectedCentersSec = ((starts - 1) + winSamples/2) / cfg.fs;
        if max(abs(double(D.windowTimes(:)) - expectedCentersSec(:))) > 1e-6
            error('SIFT window centers do not match the expected 6 s / 4 s sample windows.');
        end

        preFile = fullfile(cfg.cacheDir, [erase(char(FileName(i)), '.txt') '.mat']);
        if ~isfile(preFile), error('Missing preprocessing cache: %s', preFile); end
        P = load(preFile, 'dataA', 'dataB');
        if strcmp(char(Version(i)), 'A')
            rawWindowData = double(P.dataA);
        else
            rawWindowData = double(P.dataB);
        end
        if size(rawWindowData,1) ~= nCh || size(rawWindowData,2) ~= cfg.nSamples
            error('Preprocessed EEG has unexpected dimensions for %s.', char(FileName(i)));
        end

        Xconn = zeros(nWindowsExpected, nFeatures, 'single');
        Xstat = zeros(nWindowsExpected, nBands*nCh*cfg.nFeat, 'single');
        for w = 1:nWindowsExpected
            ix = starts(w):(starts(w) + winSamples - 1);
            Xstat(w,:) = single(mwl_features(cfg, rawWindowData(:,ix)));
        end
        for b = 1:nBands
            lo = cfg.bandEdgesHz(b,1);
            hi = cfg.bandEdgesHz(b,2);
            if b == nBands
                fidx = D.freqs >= lo & D.freqs <= hi;
            else
                fidx = D.freqs >= lo & D.freqs < hi;
            end
            if ~any(fidx)
                error('No frequency bins fall in band %s (%g-%g Hz).', ...
                    cfg.bandNames{b}, lo, hi);
            end
            bandConn = mean(double(D.dDTF(:,:,fidx,:)), 3, 'omitnan');
            for w = 1:nWindowsExpected
                Mband = bandConn(:,:,1,w);
                cols = (b-1)*nEdges + (1:nEdges);
                Xconn(w,cols) = single(reshape(Mband, 1, []));
            end
        end
        if any(~isfinite(Xconn(:))) || any(~isfinite(Xstat(:)))
            error('Connectivity or Statistical+PSD feature matrix contains non-finite values.');
        end

        bandNames = cfg.bandNames;
        bandEdgesHz = cfg.bandEdgesHz;
        featureNamesStat = mwl_feature_names(cfg);
        featureNamesConn = featureNames;
        windowMeta = table( ...
            repmat(Subject(i),nWindowsExpected,1), ...
            repmat(Label(i),nWindowsExpected,1), ...
            repmat(Condition(i),nWindowsExpected,1), ...
            repmat(FileName(i),nWindowsExpected,1), ...
            repmat(Version(i),nWindowsExpected,1), ...
            (1:nWindowsExpected)', starts(:), starts(:)+winSamples-1, ...
            double(D.windowTimes(:)), ...
            'VariableNames', {'Subject','Label','Condition','FileName','Version', ...
            'WindowIndex','StartSample','EndSample','WindowCenterSec'});
        mwlConnectivityInfo = struct( ...
            'siftTag', cfg.siftTag, ...
            'method', cfg.siftDdtfMethod, ...
            'absvalsq', cfg.siftAbsvalsq, ...
            'subject', Subject(i), ...
            'label', Label(i), ...
            'condition', char(Condition(i)), ...
            'fileName', char(FileName(i)), ...
            'version', char(Version(i)), ...
            'sourceDdtfFile', sourceFile, ...
            'sourceDdtfDatenum', src.datenum, ...
            'numWindows', nWindowsExpected, ...
            'numFeatures', nFeatures + size(Xstat,2), ...
            'numConnFeatures', nFeatures, ...
            'numStatFeatures', size(Xstat,2), ...
            'numEdges', nEdges, ...
            'numBands', nBands, ...
            'frequencyAggregation', 'mean within band', ...
            'statFeatureSource', 'mwl_features on matched 6 s windows', ...
            'sampleUnit', 'SIFT sliding window', ...
            'windowTimeUnit', 'seconds', ...
            'diagonalEdgesRetained', true, ...
            'edgeOrder', 'MATLAB column-major: row channel varies fastest', ...
            'directionConvention', 'SIFT DTF(i,j): column j is source and row i is target/sink');
        save(outFile, 'Xconn','Xstat','windowMeta','edgeMap', ...
            'featureNamesConn','featureNamesStat','bandNames','bandEdgesHz', ...
            'mwlConnectivityInfo','-v7.3');
        NumWindows(i) = nWindowsExpected;
        NumFeatures(i) = nFeatures + size(Xstat,2);
        Status(i) = "created";
        nNew = nNew + 1;
        if mod(i,8) == 0 || i == n
            mwl_log('INFO', 'features=%d/%d created=%d cached=%d elapsed=%.1fmin', ...
                i,n,nNew,nCached,toc(t0)/60);
        end
    catch ME
        Status(i) = "failed";
        nFail = nFail + 1;
        mwl_log('ERROR', 'feature conversion failed for %s/%s/%s where=%s msg=%s', ...
            FileName(i),Condition(i),Version(i),mwl_err_where(ME),ME.message);
    end
end

T = table(Subject,Label,Condition,FileName,Version,OutputFile,NumWindows,NumFeatures,Status);
outIndex = fullfile(cfg.resultsDir, sprintf('connectivity_features_index_%s.csv', cfg.siftTag));
writetable(T,outIndex);
mwl_log('INFO', 'connectivity feature summary created=%d cached=%d failed=%d index=%s elapsed=%.1fmin', ...
    nNew,nCached,nFail,outIndex,toc(t0)/60);
if nFail > 0
    error('step15:failed', '%d connectivity feature conversion(s) failed. See log and index CSV.',nFail);
end
mwl_log('INFO', 'STEP 15 DONE');
end
