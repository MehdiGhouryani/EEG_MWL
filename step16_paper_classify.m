function step16_paper_classify()
% Step 16: leakage-aware AUC selection and classification for paper dDTF feature sets.
% Each row is one 6 s SIFT window. Tracks:
%   window_7fold      - random windows; leakage risk across windows of the same recording
%   recording_7fold   - all windows of a recording stay together; a subject's conditions may split
%   subject_7fold     - both conditions and all windows of a subject stay together
%
% Paper targets:
%   gamma_stat_psd_NN  : Statistical+PSD / Gamma / NN
%   theta_conn_stat_DT : Connectivity+Statistical / Theta / DT
% Additional comparisons:
%   conn_top150_SVM    : Top-30 connections in each of five bands / SVM
%   conn_psd_top150_NB : Top-30 connections in each band + PSD-only features / NB
%
% Top-30 AUC ranking is recalculated inside each training fold. Test rows never
% participate in edge selection. Fixed v7 classifier defaults are used; exact
% paper hyperparameters are not fully specified.
cfg = setup_project(false);
mwl_log('INIT', 'step16');

indexFile = fullfile(cfg.resultsDir, sprintf('connectivity_features_index_%s.csv', cfg.siftTag));
mwl_require_file(indexFile, 'step15_connectivity_features');
M = readtable(indexFile);
if any(~ismember(string(M.Status), ["created","cached"]))
    error('step16:invalidInput', 'Connectivity feature index contains failed/missing rows.');
end

targets = struct( ...
    'name', {'gamma_stat_psd_NN','theta_conn_stat_DT','conn_top150_SVM','conn_psd_top150_NB'}, ...
    'model', {'NN','DT','SVM','NB'}, ...
    'mode', {'stat_band_all','theta_conn_stat','conn_top150','conn_psd_top150'}, ...
    'band', {5,2,0,0});
versions = {'A','B'};
tracks = {'window_7fold','recording_7fold','subject_7fold'};
nRep = min(cfg.nRep, 3);
nFold = cfg.nFold;

raw = table(strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
    zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1), ...
    'VariableNames', {'Track','Version','Target','Model','Repeat', ...
    'Accuracy','BalancedAccuracy','Precision','Recall','F1'});
selections = table(strings(0,1),strings(0,1),strings(0,1),zeros(0,1), ...
    zeros(0,1),strings(0,1),zeros(0,1),strings(0,1),strings(0,1),zeros(0,1), ...
    'VariableNames', {'Track','Version','Target','Repeat','Fold','Band', ...
    'EdgeIndex','RowChannel','ColumnChannel','AUC'});

t0 = tic;
for v = 1:numel(versions)
    ver = versions{v};
    [Xconn,Xstat,y,subject,recordId,edgeMap] = load_version_features(M,ver,cfg);
    nRows = numel(y);
    nBands = numel(cfg.bandNames);
    nEdges = cfg.nChannels^2;
    perBandStat = cfg.nChannels * cfg.nFeat;
    mwl_log('INFO', 'version=%s windows=%d subjects=%d recordings=%d conn=%d stat=%d', ...
        ver,nRows,numel(unique(subject)),numel(unique(recordId)),size(Xconn,2),size(Xstat,2));

    for trk = 1:numel(tracks)
        track = tracks{trk};
        if strcmp(track,'window_7fold')
            folds = make_random_window_folds(y,nFold,nRep,cfg.seed);
        elseif strcmp(track,'recording_7fold')
            folds = mwl_make_folds(recordId,nFold,nRep,cfg.seed);
        else
            folds = mwl_make_folds(subject,nFold,nRep,cfg.seed);
        end

        for t = 1:numel(targets)
            target = targets(t);
            for r = 1:nRep
                yhat = nan(nRows,1);
                for k = 1:nFold
                    te = folds(:,r) == k;
                    tr = ~te;
                    if ~any(te) || numel(unique(y(tr))) ~= 2
                        error('step16:fold', 'Invalid train/test fold for %s/%s repeat %d fold %d.', ...
                            track,target.name,r,k);
                    end

                    [Xtr,Xte,sel] = build_target_features(target,Xconn,Xstat,y, ...
                        tr,te,edgeMap,cfg);
                    yhat(te) = mwl_train_predict(target.model,Xtr,y(tr),Xte);

                    if ~isempty(sel)
                        sel.Track = repmat(string(track),height(sel),1);
                        sel.Version = repmat(string(ver),height(sel),1);
                        sel.Target = repmat(string(target.name),height(sel),1);
                        sel.Repeat = repmat(r,height(sel),1);
                        sel.Fold = repmat(k,height(sel),1);
                        sel = movevars(sel,{'Track','Version','Target','Repeat','Fold'},'Before',1);
                        selections = [selections; sel]; %#ok<AGROW>
                    end
                end
                met = calc_metrics(y,yhat);
                raw(end+1,:) = table(string(track),string(ver),string(target.name), ...
                    string(target.model),r,met(1),met(2),met(3),met(4),met(5), ...
                    'VariableNames',raw.Properties.VariableNames); %#ok<AGROW>
            end
            mwl_log('INFO', 'track=%s version=%s target=%s done elapsed=%.1fmin', ...
                track,ver,target.name,toc(t0)/60);
        end
    end
end

[G,track,ver,target,model] = findgroups(raw.Track,raw.Version,raw.Target,raw.Model);
AccuracyMean = splitapply(@(x) mean(x,'omitnan'),raw.Accuracy,G);
AccuracySD = splitapply(@(x) std(x,'omitnan'),raw.Accuracy,G);
BalancedAccuracyMean = splitapply(@(x) mean(x,'omitnan'),raw.BalancedAccuracy,G);
PrecisionMean = splitapply(@(x) mean(x,'omitnan'),raw.Precision,G);
RecallMean = splitapply(@(x) mean(x,'omitnan'),raw.Recall,G);
F1Mean = splitapply(@(x) mean(x,'omitnan'),raw.F1,G);
summary = table(track,ver,target,model,AccuracyMean,AccuracySD,BalancedAccuracyMean, ...
    PrecisionMean,RecallMean,F1Mean, ...
    'VariableNames',{'Track','Version','Target','Model','AccuracyMean','AccuracySD', ...
    'BalancedAccuracyMean','PrecisionMean','RecallMean','F1Mean'});

rawFile = fullfile(cfg.resultsDir,sprintf('paper_connectivity_raw_%s.csv',cfg.siftTag));
sumFile = fullfile(cfg.resultsDir,sprintf('paper_connectivity_summary_%s.csv',cfg.siftTag));
selFile = fullfile(cfg.resultsDir,sprintf('paper_connectivity_selected_edges_%s.csv',cfg.siftTag));
writetable(raw,rawFile);
writetable(summary,sumFile);
writetable(selections,selFile);
mwl_log('INFO','saved raw=%s summary=%s selected_edges=%s',rawFile,sumFile,selFile);
mwl_log('INFO','STEP 16 DONE');
end

function [Xconn,Xstat,y,subject,recordId,edgeMap] = load_version_features(M,versionName,cfg)
rows = M(string(M.Version) == string(versionName),:);
if height(rows) ~= cfg.nSubjects * numel(cfg.conds)
    error('step16:recordings','Version %s has %d feature files; expected %d.', ...
        versionName,height(rows),cfg.nSubjects*numel(cfg.conds));
end
Xconn = [];
Xstat = [];
y = [];
subject = [];
recordId = [];
edgeMap = table();
for i = 1:height(rows)
    f = char(string(rows.OutputFile(i)));
    S = load(f,'Xconn','Xstat','windowMeta','edgeMap');
    if ~isfield(S,'Xconn') || ~isfield(S,'Xstat') || ~isfield(S,'windowMeta') || ~isfield(S,'edgeMap')
        error('step16:cache','Feature file missing required fields: %s',f);
    end
    if i == 1
        edgeMap = S.edgeMap;
    elseif ~isequal(edgeMap,S.edgeMap)
        error('step16:edgeMap','Edge map differs between feature files.');
    end
    if size(S.Xconn,1) ~= 37 || size(S.Xstat,1) ~= 37 || height(S.windowMeta) ~= 37
        error('step16:windowCount','Feature file must contain exactly 37 windows: %s',f);
    end
    Xconn = [Xconn; double(S.Xconn)]; %#ok<AGROW>
    Xstat = [Xstat; double(S.Xstat)]; %#ok<AGROW>
    y = [y; double(S.windowMeta.Label)]; %#ok<AGROW>
    subject = [subject; double(S.windowMeta.Subject)]; %#ok<AGROW>
    recordId = [recordId; repmat(i,37,1)]; %#ok<AGROW>
end
if any(~isfinite(Xconn(:))) || any(~isfinite(Xstat(:)))
    error('step16:nonFinite','Feature matrix contains non-finite values.');
end
end

function folds = make_random_window_folds(y,nFold,nRep,seed)
n = numel(y);
folds = zeros(n,nRep);
for r = 1:nRep
    rng(seed + 5000*r);
    cp = cvpartition(y,'KFold',nFold);
    for k = 1:nFold
        folds(test(cp,k),r) = k;
    end
end
end

function [Xtr,Xte,sel] = build_target_features(target,Xconn,Xstat,y,tr,te,edgeMap,cfg)
nCh = cfg.nChannels;
nFeat = cfg.nFeat;
nEdges = nCh*nCh;
nBands = numel(cfg.bandNames);
perBandConn = nEdges;
perBandStat = nCh*nFeat;
sel = table(strings(0,1),zeros(0,1),strings(0,1),strings(0,1),zeros(0,1), ...
    'VariableNames',{'Band','EdgeIndex','RowChannel','ColumnChannel','AUC'});

switch target.mode
    case 'stat_band_all'
        statCols = stat_band_columns(target.band,nCh,nFeat,true);
        Xtr = Xstat(tr,statCols);
        Xte = Xstat(te,statCols);

    case 'theta_conn_stat'
        b = target.band;
        bandCols = (b-1)*perBandConn + (1:perBandConn);
        [connCols,edgeIdx,auc] = select_top_edges(Xconn(tr,bandCols),y(tr), ...
            bandCols,edgeMap,30);
        statCols = stat_band_columns(b,nCh,nFeat,false);
        Xtr = [Xstat(tr,statCols), Xconn(tr,connCols)];
        Xte = [Xstat(te,statCols), Xconn(te,connCols)];
        sel = selection_table(cfg.bandNames{b},edgeIdx,auc,edgeMap);

    case {'conn_top150','conn_psd_top150'}
        connCols = [];
        for b = 1:nBands
            bandCols = (b-1)*perBandConn + (1:perBandConn);
            [chosen,edgeIdx,auc] = select_top_edges(Xconn(tr,bandCols),y(tr), ...
                bandCols,edgeMap,30);
            connCols = [connCols,chosen]; %#ok<AGROW>
            sel = [sel; selection_table(cfg.bandNames{b},edgeIdx,auc,edgeMap)]; %#ok<AGROW>
        end
        if strcmp(target.mode,'conn_top150')
            Xtr = Xconn(tr,connCols);
            Xte = Xconn(te,connCols);
        else
            psdCols = psd_columns(nBands,nCh,nFeat);
            Xtr = [Xconn(tr,connCols),Xstat(tr,psdCols)];
            Xte = [Xconn(te,connCols),Xstat(te,psdCols)];
        end

    otherwise
        error('step16:target','Unknown target mode: %s',target.mode);
end
end

function cols = stat_band_columns(band,nCh,nFeat,includePSD)
cols = [];
for c = 1:nCh
    base = (band-1)*nCh*nFeat + (c-1)*nFeat;
    if includePSD
        f = 1:nFeat;
    else
        f = 1:(nFeat-1); % 10 statistical features; PSD is the 11th feature
    end
    cols = [cols,base+f]; %#ok<AGROW>
end
end

function cols = psd_columns(nBands,nCh,nFeat)
cols = zeros(1,nBands*nCh);
k = 0;
for b = 1:nBands
    for c = 1:nCh
        k = k + 1;
        cols(k) = (b-1)*nCh*nFeat + (c-1)*nFeat + nFeat;
    end
end
end

function [chosen,edgeIdx,selectedAuc] = select_top_edges(X,y,bandCols,edgeMap,topK)
% Empirical univariate rank-AUC on training rows only. This is leakage-safe,
% but is an approximation to the paper's described 7-fold LDA-based AUC scoring.
valid = find(~edgeMap.IsDiagonal);
if size(X,2) ~= height(edgeMap)
    error('step16:edgeCount','Connectivity columns and edge map do not match.');
end
X = X(:,valid);
R = zeros(size(X));
for j = 1:size(X,2)
    R(:,j) = tiedrank(X(:,j));
end
n1 = sum(y == 1);
n0 = sum(y == 0);
if n1 == 0 || n0 == 0
    error('step16:classCount','Both classes are required for AUC selection.');
end
auc = (sum(R(y == 1,:),1) - n1*(n1+1)/2) / (n1*n0);
[~,ord] = sort(abs(auc-0.5),'descend');
k = min(topK,numel(ord));
ord = ord(1:k);
edgeIdx = valid(ord);
chosen = bandCols(edgeIdx);
selectedAuc = auc(ord);
end

function T = selection_table(band,edgeIdx,auc,edgeMap)
T = table(repmat(string(band),numel(edgeIdx),1),edgeIdx(:), ...
    edgeMap.RowChannel(edgeIdx),edgeMap.ColumnChannel(edgeIdx),auc(:), ...
    'VariableNames',{'Band','EdgeIndex','RowChannel','ColumnChannel','AUC'});
end

function m = calc_metrics(y,yh)
if numel(y) ~= numel(yh) || any(~isfinite(yh))
    m = nan(1,5);
    return
end
TP = sum(yh == 1 & y == 1);
TN = sum(yh == 0 & y == 0);
FP = sum(yh == 1 & y == 0);
FN = sum(yh == 0 & y == 1);
acc = (TP+TN)/numel(y);
sensitivity = TP/max(TP+FN,1);
specificity = TN/max(TN+FP,1);
balacc = (sensitivity+specificity)/2;
precision = TP/max(TP+FP,1);
recall = sensitivity;
f1 = 2*precision*recall/max(precision+recall,eps);
m = [acc balacc precision recall f1];
end
