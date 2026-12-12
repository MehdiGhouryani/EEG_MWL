function step10_ic_profiles()
% Step 10 (diagnostic, run after step9): profile of every ICA component for the two fits.
%   fit B05: ICA on the 0.5-45 Hz data (original version B).
%   fit C1 : ICA on the 1-45 Hz copy (version C, step9).
% Per component: ICLabel P(Eye), removed flag, scalp share on frontal (AF3, AF4) and
% posterior (P7, P8, O1, O2) channels, low-frequency ratio (0.5-4 Hz) and theta ratio (4-8 Hz).
% The activations are computed on the same 0.5-45 Hz data for both fits, so they are comparable.
% Also checks that the ICA runs reproduce the removed counts saved by steps 3 and 9.
cfg = setup_project(true);
if ~isfield(cfg, 'icaHighpassHz')
    cfg.icaHighpassHz = 1;
end
mwl_log('INIT', 'step10');
t0 = tic;

sumFile = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
hpTag   = sprintf('%ghz', cfg.icaHighpassHz);
cFile   = fullfile(cfg.resultsDir, sprintf('features_C_%s_%s.mat', hpTag, cfg.tag));
mwl_require_file(sumFile, 'step3_preprocess');
mwl_require_file(cFile, 'step9_ica1hz');
S  = readtable(sumFile);
Cm = load(cFile, 'meta');
n  = height(S);
nIC = cfg.nIC;
front = ismember(cfg.chanNames, {'AF3', 'AF4'});
post  = ismember(cfg.chanNames, {'P7', 'P8', 'O1', 'O2'});

maxRows    = 2 * n * nIC;
Fit        = strings(maxRows, 1);
Rec        = zeros(maxRows, 1);
Subject    = zeros(maxRows, 1);
Label      = zeros(maxRows, 1);
IC         = zeros(maxRows, 1);
PEye       = zeros(maxRows, 1);
Removed    = zeros(maxRows, 1);
FrontShare = zeros(maxRows, 1);
PostShare  = zeros(maxRows, 1);
LowRatio   = zeros(maxRows, 1);
ThetaRatio = zeros(maxRows, 1);
repB = zeros(n, 1);
repC = zeros(n, 1);
r = 0;

for i = 1:n
    fname = char(string(S.FileName(i)));
    D = load(fullfile(cfg.cacheDir, [erase(fname, '.txt') '.mat']), 'dataA');
    A = double(D.dataA);
    EEG = mwl_make_eeg(cfg, A);
    for f = 1:2
        if f == 1
            fitName = 'B05';
            Ecopy = EEG;
        else
            fitName = 'C1';
            Ecopy = mwl_filter_copy(cfg, EEG);
        end
        [M, Minv, pEye, nRem] = mwl_ica_fit(cfg, Ecopy);
        if f == 1
            repB(i) = nRem;
        else
            repC(i) = nRem;
        end
        act = M * A;                                  % activations on the 0.5-45 Hz data
        for k = 1:numel(pEye)
            w = abs(Minv(:, k));
            [pxx, fr] = pwelch(act(k, :), hamming(cfg.welchWin), cfg.welchOvlp, ...
                cfg.welchWin, cfg.fs);
            tot = sum(pxx(fr >= 0.5 & fr <= 45));
            r = r + 1;
            Fit(r)        = fitName;
            Rec(r)        = i;
            Subject(r)    = S.Subject(i);
            Label(r)      = S.Label(i);
            IC(r)         = k;
            PEye(r)       = pEye(k);
            Removed(r)    = double(pEye(k) >= cfg.eyeThresh);
            FrontShare(r) = sum(w(front)) / sum(w);
            PostShare(r)  = sum(w(post)) / sum(w);
            LowRatio(r)   = sum(pxx(fr >= 0.5 & fr < 4)) / tot;
            ThetaRatio(r) = sum(pxx(fr >= 4 & fr < 8)) / tot;
        end
    end
    if mod(i, 8) == 0 || i == n
        mwl_log('INFO', 'rec=%02d/%d elapsed=%.1fmin eta=%.1fmin', i, n, ...
            toc(t0) / 60, toc(t0) / i * (n - i) / 60);
    end
end

T = table(Fit(1:r), Rec(1:r), Subject(1:r), Label(1:r), IC(1:r), PEye(1:r), ...
    Removed(1:r), FrontShare(1:r), PostShare(1:r), LowRatio(1:r), ThetaRatio(1:r), ...
    'VariableNames', {'Fit', 'Rec', 'Subject', 'Label', 'IC', 'PEye', 'Removed', ...
    'FrontShare', 'PostShare', 'LowRatio', 'ThetaRatio'});
writetable(T, fullfile(cfg.resultsDir, sprintf('ic_profiles_%s_%s.csv', hpTag, cfg.tag)));

% reproduction checks: the same ICA settings should give the same removed counts
nRepB = sum(repB == S.EyeICs);
nRepC = sum(repC == Cm.meta.EyeICs_C);
mwl_log('INFO', 'reproduction: B05 removed counts equal step3 in %d of %d recordings', nRepB, n);
mwl_log('INFO', 'reproduction: C1 removed counts equal step9 in %d of %d recordings', nRepC, n);
if nRepB < n || nRepC < n
    mwl_log('WARN', ['ICA counts differ from saved results in some recordings; B05 can differ ' ...
        'slightly because the cache stores single precision']);
end

% removed components versus kept components, per fit
vars = {'LowRatio', 'ThetaRatio', 'FrontShare', 'PostShare'};
fits = {'B05', 'C1'};
for f = 1:2
    sel = T.Fit == fits{f};
    rem = sel & (T.Removed == 1);
    kep = sel & (T.Removed == 0);
    mwl_log('INFO', 'fit=%s removed ICs=%d kept ICs=%d', fits{f}, sum(rem), sum(kep));
    if sum(rem) == 0 || sum(kep) == 0
        continue
    end
    for v = 1:numel(vars)
        x = T.(vars{v});
        p = ranksum(x(rem), x(kep));
        mwl_log('INFO', 'fit=%s %-10s median removed=%.3f kept=%.3f rank-sum p=%.2g', ...
            fits{f}, vars{v}, median(x(rem)), median(x(kep)), p);
    end
end
mwl_log('INFO', 'saved ic_profiles_%s_%s.csv sec=%.1f', hpTag, cfg.tag, toc(t0));
mwl_log('INFO', 'STEP 10 DONE');
end
