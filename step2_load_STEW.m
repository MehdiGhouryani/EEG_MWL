function T = step2_load_STEW()
% Step 2: check the 96 STEW files (48 subjects x lo/hi) and write the metadata table.
cfg = setup_project(false);
mwl_log('INIT', 'step2');
t0 = tic;

nFiles    = cfg.nSubjects * numel(cfg.conds);
Subject   = zeros(nFiles, 1);
Condition = strings(nFiles, 1);
Label     = zeros(nFiles, 1);
FileName  = strings(nFiles, 1);
NRows     = zeros(nFiles, 1);
NCols     = zeros(nFiles, 1);
NaNCount  = zeros(nFiles, 1);
Status    = strings(nFiles, 1);

mwl_log('INFO', 'data folder=%s expected files=%d', cfg.dataDir, nFiles);
r = 0;
for s = 1:cfg.nSubjects
    for c = 1:numel(cfg.conds)
        r = r + 1;
        fname = sprintf('sub%02d_%s.txt', s, cfg.conds{c});
        Subject(r)   = s;
        Condition(r) = cfg.conds{c};
        Label(r)     = c - 1;
        FileName(r)  = fname;

        fpath = fullfile(cfg.dataDir, fname);
        if ~isfile(fpath)
            Status(r) = "missing";
            mwl_log('ERROR', 'file=%s status=missing', fname);
            continue
        end

        X = readmatrix(fpath);
        NRows(r)    = size(X, 1);
        NCols(r)    = size(X, 2);
        NaNCount(r) = sum(isnan(X(:)));

        if NCols(r) ~= cfg.nChannels || any(~isfinite(X(:)))
            Status(r) = "bad";
            mwl_log('ERROR', 'file=%s status=bad rows=%d cols=%d nan=%d (non-finite or channel mismatch)', ...
                fname, NRows(r), NCols(r), NaNCount(r));
        elseif NRows(r) ~= cfg.nSamples
            Status(r) = "bad";
            mwl_log('ERROR', 'file=%s status=bad rows=%d expected=%d', ...
                fname, NRows(r), cfg.nSamples);
        else
            Status(r) = "ok";
        end
    end
end

T = table(Subject, Condition, Label, FileName, NRows, NCols, NaNCount, Status);
writetable(T, fullfile(cfg.resultsDir, 'metadata_STEW.csv'));

nOk      = sum(Status == "ok");
nWarn    = sum(Status == "warn");
nProblem = sum(Status == "bad" | Status == "missing");
mwl_log('INFO', 'summary ok=%d warn=%d bad_or_missing=%d sec=%.1f', ...
    nOk, nWarn, nProblem, toc(t0));
if nProblem > 0
    alt = dir(fullfile(cfg.root, 'data', '**', 'sub01_lo.txt'));
    alt = alt(~strcmp({alt.folder}, cfg.dataDir));
    if ~isempty(alt)
        mwl_log('ERROR', 'files found elsewhere: %s. Move them to %s or run prepare_data.', ...
            alt(1).folder, cfg.dataDir);
    else
        mwl_log('ERROR', 'Check metadata_STEW.csv. To restore from ZIP run prepare_data(zipPath).');
    end
    error('step2:badFiles', '%d file(s) are missing or invalid. See the log.', nProblem);
end
mwl_log('INFO', 'STEP 2 DONE');
end
