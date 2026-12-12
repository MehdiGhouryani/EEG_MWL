function harness_summarize_v6()
% Summary of the v6 diagnostics WITHOUT re-running steps 10 and 11.
% Reads the outputs (CSV/MAT) and the newest step10/step11 logs, checks them against steps 3,
% 5 and 9, applies the decision rules fixed in advance (D1, D2), and writes
% results\harness_v6_summary.txt.
% Fixes relative to harness_run_v6:
%   - text columns are normalised with string() (readtable returns cellstr for text by default)
%   - the original accuracies are checked on all 48 subjects against the step9 numbers
%   - the 44 subjects of step11 are compared with their own original gap
%   - adds: difference-of-gaps test, selection check for excluded subjects, Holm correction
cfg = setup_project(false);
if ~isfield(cfg, 'icaHighpassHz')
    cfg.icaHighpassHz = 1;
end
hpTag    = sprintf('%ghz', cfg.icaHighpassHz);
sumFile  = fullfile(cfg.resultsDir, sprintf('preproc_summary_%s.csv', cfg.tag));
featFile = fullfile(cfg.resultsDir, sprintf('features_C_%s_%s.mat', hpTag, cfg.tag));
predFile = fullfile(cfg.resultsDir, sprintf('predictions_%s.mat', cfg.tag));
profFile = fullfile(cfg.resultsDir, sprintf('ic_profiles_%s_%s.csv', hpTag, cfg.tag));
bfFile   = fullfile(cfg.resultsDir, sprintf('blinkfree_%s.csv', cfg.tag));
subFile  = fullfile(cfg.resultsDir, sprintf('subject_test_%s.csv', cfg.tag));
outFile  = fullfile(cfg.resultsDir, 'harness_v6_summary.txt');

out = {};
out{end + 1} = sprintf('HARNESS SUMMARY v6 (no re-run) | %s | MATLAB %s', ...
    datestr(now, 'yyyy-mm-dd HH:MM:SS'), version);
out{end + 1} = sprintf('config: tag=%s useASR=%d eyeThresh=%.2f icaHighpassHz=%g', ...
    cfg.tag, cfg.useASR, cfg.eyeThresh, cfg.icaHighpassHz);

req  = {sumFile, featFile, predFile, profFile, bfFile, subFile};
miss = req(~cellfun(@isfile, req));
if ~isempty(miss)
    out{end + 1} = ['MISSING: ' strjoin(miss, '; ')];
    mwl_write_lines(outFile, out);
    error('summary:missing', 'Missing outputs. See %s', outFile);
end
out{end + 1} = ['STATUS step10: ' log_status(cfg, 10)];
out{end + 1} = ['STATUS step11: ' log_status(cfg, 11)];

% ---- reproduction of removed-IC counts (steps 3 and 9)
P = readtable(profFile);
P.Fit = string(P.Fit);
S  = readtable(sumFile);
Lc = load(featFile, 'meta');
n  = height(S);
cntC = accumarray(P.Rec(P.Fit == "C1"), P.Removed(P.Fit == "C1"), [n 1]);
cntB = accumarray(P.Rec(P.Fit == "B05"), P.Removed(P.Fit == "B05"), [n 1]);
eC = Lc.meta.EyeICs_C;
eB = S.EyeICs;
out{end + 1} = sprintf(['reproduction C1 vs step9: same per recording in %d of %d; ' ...
    'total %d (step9 total %d)'], sum(cntC == eC), n, sum(cntC), sum(eC)); %#ok<AGROW>
out{end + 1} = sprintf(['reproduction B05 vs step3: same per recording in %d of %d; ' ...
    'total %d (step3 total %d)'], sum(cntB == eB), n, sum(cntB), sum(eB)); %#ok<AGROW>

% ---- D2: removed vs kept ICs (rules fixed in advance)
vars   = {'LowRatio', 'ThetaRatio', 'FrontShare', 'PostShare'};
fits   = {'B05', 'C1'};
labels = cell(1, 2);
for f = 1:2
    sel = P.Fit == fits{f};
    rem = sel & (P.Removed == 1);
    kep = sel & (P.Removed == 0);
    R = struct();
    for v = 1:numel(vars)
        x = P.(vars{v});
        R.(vars{v}) = struct('mr', median(x(rem)), 'mk', median(x(kep)), ...
            'p', ranksum(x(rem), x(kep)));
    end
    if R.ThetaRatio.p < 0.05 && R.ThetaRatio.mr > R.ThetaRatio.mk && R.FrontShare.mr > 0.30
        labels{f} = 'FMtheta-like';
    elseif R.LowRatio.mr > R.LowRatio.mk && R.ThetaRatio.mr <= R.ThetaRatio.mk
        labels{f} = 'blink-like';
    elseif all(cellfun(@(v) R.(v).p >= 0.05, vars))
        labels{f} = 'not discriminative';
    else
        labels{f} = 'mixed';
    end
    out{end + 1} = sprintf(['D2 fit=%s removed=%d kept=%d | LowRatio med %.3f vs %.3f (p=%.2g) | ' ...
        'ThetaRatio med %.3f vs %.3f (p=%.2g) | FrontShare med removed=%.3f | ' ...
        'PostShare med %.3f vs %.3f (p=%.2g)'], fits{f}, sum(rem), sum(kep), ...
        R.LowRatio.mr, R.LowRatio.mk, R.LowRatio.p, R.ThetaRatio.mr, R.ThetaRatio.mk, ...
        R.ThetaRatio.p, R.FrontShare.mr, R.PostShare.mr, R.PostShare.mk, R.PostShare.p); %#ok<AGROW>
end
out{end + 1} = sprintf('DECISION D2 (removed ICs): B05: %s | C1: %s', labels{1}, labels{2}); %#ok<AGROW>

% ---- D1: blink-window test (step11), subjects with both recordings valid
B   = readtable(bfFile);
gBF = B.GapBlinkfree;
gOR = B.GapOrig;
nB  = height(B);
rng(cfg.seed);
bs = zeros(2000, 1);
for b = 1:2000
    bs(b) = mean(gBF(randi(nB, nB, 1)));
end
ci  = prctile(bs, [2.5 97.5]);
pBF = signrank(B.AccB_blinkfree, B.AccA_blinkfree);
dG  = gBF - gOR;
rng(cfg.seed + 1);
bd = zeros(2000, 1);
for b = 1:2000
    bd(b) = mean(dG(randi(nB, nB, 1)));
end
cid   = prctile(bd, [2.5 97.5]);
pDiff = signrank(dG);
ratio = mean(gBF) / mean(gOR);
out{end + 1} = sprintf(['blink-free (n=%d): A=%.2f B=%.2f gap=%+.2f 95%%CI [%+.2f, %+.2f] ' ...
    'signrank p=%.4f'], nB, mean(B.AccA_blinkfree), mean(B.AccB_blinkfree), mean(gBF), ...
    ci(1), ci(2), pBF); %#ok<AGROW>
out{end + 1} = sprintf('original on the same n=%d: A=%.2f B=%.2f gap=%+.2f', nB, ...
    mean(B.AccA_orig), mean(B.AccB_orig), mean(gOR)); %#ok<AGROW>
out{end + 1} = sprintf('ratio blink-free gap / original gap = %.2f', ratio); %#ok<AGROW>
out{end + 1} = sprintf(['difference of gaps (blink-free minus original) = %+.2f 95%%CI ' ...
    '[%+.2f, %+.2f] signrank p=%.4f'], mean(dG), cid(1), cid(2), pDiff); %#ok<AGROW>
if abs(mean(gOR)) < 0.5
    d1 = 'NOT JUDGED (original gap too small)';
elseif sign(mean(gBF)) ~= sign(mean(gOR))
    d1 = 'INCONCLUSIVE (opposite sign)';
elseif ratio <= 0.5
    d1 = 'gap largely disappears after blink-window removal (supports A)';
elseif ratio >= 0.8 && (ci(2) < 0 || ci(1) > 0)
    d1 = 'gap persists after blink-window removal (supports B or C)';
else
    d1 = 'INCONCLUSIVE';
end
if pDiff >= 0.05
    d1 = [d1 ' | note: the difference between the two gaps is not significant'];
end
out{end + 1} = sprintf('DECISION D1 (blink windows): %s', d1); %#ok<AGROW>

% ---- consistency with step9 and selection check (48 subjects, sets 1..6)
PR   = load(predFile);
aA0  = mwl_subject_acc(PR.predAll{1}, PR.y, PR.subj, 1:6);
aB0  = mwl_subject_acc(PR.predAll{2}, PR.y, PR.subj, 1:6);
allS = unique(double(PR.subj));
gAll = aB0 - aA0;
out{end + 1} = sprintf(['original, all %d subjects (step9 check): A=%.2f B=%.2f gap=%+.2f ' ...
    '[step9 overall: A=67.2 B=64.4 gap=-2.8]'], numel(allS), mean(aA0), mean(aB0), mean(gAll)); %#ok<AGROW>
inc = ismember(allS, double(B.Subject));
out{end + 1} = sprintf(['selection check: %d subject(s) excluded by step11; their original gap ' ...
    '= %+.2f (mean); included subjects = %+.2f (mean)'], sum(~inc), mean(gAll(~inc)), ...
    mean(gAll(inc))); %#ok<AGROW>

% ---- set-level tests from step6 (48 subjects) with Holm correction
ST = readtable(subFile);
ST.Set = string(ST.Set);
isSet = ST.Set ~= "overall";
pRaw  = ST.P_signrank(isSet);
pHolm = mwl_holm(pRaw);
setRows = find(isSet);
out{end + 1} = 'set-level paired tests, original 48 subjects (raw p -> Holm p):'; %#ok<AGROW>
for k = 1:numel(setRows)
    r = setRows(k);
    out{end + 1} = sprintf('  %-8s diff(B-A)=%+.2f raw p=%.4f holm p=%.4f', ...
        char(ST.Set(r)), ST.Diff(r), pRaw(k), pHolm(k)); %#ok<AGROW>
end
ov = ST.Set == "overall";
out{end + 1} = sprintf('  overall  diff(B-A)=%+.2f p=%.4f (single test, no correction)', ...
    ST.Diff(ov), ST.P_signrank(ov)); %#ok<AGROW>

out{end + 1} = 'NOTE: steps 10 and 11 were not re-run; all numbers come from existing outputs.'; %#ok<AGROW>
mwl_write_lines(outFile, out);
disp(strjoin(out, newline));
disp(['HARNESS SUMMARY DONE: ' outFile]);
end

function s = log_status(cfg, stepNo)
% Newest log of a step and whether it ends with its DONE line.
d = dir(fullfile(cfg.logDir, sprintf('step%d_*.log', stepNo)));
if isempty(d)
    s = 'NO LOG FOUND';
    return
end
[~, ix] = max([d.datenum]);
txt = fileread(fullfile(d(ix).folder, d(ix).name));
if contains(txt, sprintf('STEP %d DONE', stepNo))
    s = sprintf('OK (%s)', d(ix).name);
else
    s = sprintf('NOT COMPLETE (%s)', d(ix).name);
end
end
