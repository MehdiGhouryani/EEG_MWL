function step16_paper_classify()
% Step 16: nested, leakage-aware edge ranking and paper-target classification.
% Outer tracks:
%   window_7fold             - random windows; intentionally optimistic diagnostic
%   recording_grouped_7fold  - all windows from a recording stay together
%   subject_grouped_7fold    - both recordings and all windows from a subject stay together
%
% For every outer training fold, connection ranking uses out-of-fold scores
% from a univariate LDA rule in an INNER 7-fold CV. Test-fold data are never
% used for feature ranking. The 7-fold LDA AUC is calculated independently
% for each directed edge and band.
%
% Metrics are reported per window, after majority-vote aggregation to recording
% level, and as mean recording correctness per subject. "subject_grouped"
% describes the split; the subject metric separately summarizes each person's
% paired recordings and is not a single-label subject classification.
cfg = setup_project(false);
mwl_log('INIT', 'step16');
if ~isempty(cfg.siftSubjectSubset)
    error('step16:smokeSubset', ...
        'Step16 requires the full subject cohort. Clear MWL_SIFT_SUBJECTS before classification.');
end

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
tracks = {'window_7fold','recording_grouped_7fold','subject_grouped_7fold'};
nRep = min(cfg.nRep, 3);
nFold = cfg.nFold;
if nFold ~= 7
    error('step16:foldCount', 'Paper edge ranking requires 7-fold inner CV; configured nFold=%d.',nFold);
end

rawNames = {'Track','Version','Target','Model','Repeat', ...
    'WindowAccuracy','WindowBalancedAccuracy','WindowPrecision','WindowRecall','WindowF1', ...
    'RecordingAccuracy','RecordingBalancedAccuracy','RecordingPrecision','RecordingRecall','RecordingF1', ...
    'NumWindows','NumRecordings','SubjectAccuracyMean','SubjectAccuracySD','NumSubjects'};
raw = table(strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
    zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1), ...
    zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1), ...
    zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),zeros(0,1),'VariableNames',rawNames);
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
    mwl_log('INFO', 'version=%s windows=%d subjects=%d recordings=%d conn=%d stat=%d', ...
        ver,nRows,numel(unique(subject)),numel(unique(recordId)),size(Xconn,2),size(Xstat,2));

    for trk = 1:numel(tracks)
        track = tracks{trk};
        folds = make_track_folds(y,recordId,subject,track,nFold,nRep,cfg.seed);

        for r = 1:nRep
            for k = 1:nFold
                te = folds(:,r) == k;
                tr = ~te;
                if ~any(te) || numel(unique(y(tr))) ~= 2 || numel(unique(y(te))) ~= 2
                    error('step16:fold', 'Invalid outer fold for %s repeat %d fold %d.',track,r,k);
                end

                % Compute each band's edge ranking once and reuse it across
                % all targets in this exact outer training fold.
                selectedByBand = cell(nBands,1);
                selectionByBand = cell(nBands,1);
                selectionReady = false;

                for t = 1:numel(targets)
                    target = targets(t);
                    needsConn = ~strcmp(target.mode,'stat_band_all');
                    if needsConn && ~selectionReady
                        for b = 1:nBands
                            bandCols = (b-1)*nEdges + (1:nEdges);
                            [chosen,edgeIdx,auc] = select_top_edges( ...
                                Xconn(tr,bandCols),y(tr),bandCols,edgeMap,30, ...
                                recordId(tr),subject(tr),track,nFold, ...
                                cfg.seed + 1000*find(strcmp(tracks,track)) + 100*r + k);
                            selectedByBand{b} = chosen;
                            selectionByBand{b} = selection_table(cfg.bandNames{b},edgeIdx,auc,edgeMap);
                        end
                        selectionReady = true;
                    end

                    [Xtr,Xte,sel] = build_target_features(target,Xconn,Xstat, ...
                        tr,te,selectedByBand,selectionByBand,cfg);
                    % Pair classifier randomness across versions and make each
                    % outer-fold/target fit independently reproducible.
                    rng(cfg.seed + 10000*find(strcmp(tracks,track)) + ...
                        1000*r + 10*k + t,'twister');
                    pred = mwl_train_predict(target.model,Xtr,y(tr),Xte);
                    if numel(pred) ~= sum(te) || any(~isfinite(pred))
                        error('step16:modelFailure', ...
                            'Model %s failed for %s/%s repeat %d fold %d; refusing to report partial metrics.', ...
                            target.model,track,target.name,r,k);
                    end
                    % Store predictions in a per-target buffer indexed by repeat/fold.
                    predictionKey = sprintf('%s_%s_%s_%d',ver,track,target.name,r);
                    if ~exist('predictionBuffers','var')
                        predictionBuffers = containers.Map('KeyType','char','ValueType','any');
                    end
                    if ~isKey(predictionBuffers,predictionKey)
                        predictionBuffers(predictionKey) = nan(nRows,1);
                    end
                    current = predictionBuffers(predictionKey);
                    current(te) = pred;
                    predictionBuffers(predictionKey) = current;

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
            end

            % All windows receive exactly one out-of-fold prediction per repeat.
            for t = 1:numel(targets)
                target = targets(t);
                predictionKey = sprintf('%s_%s_%s_%d',ver,track,target.name,r);
                yh = predictionBuffers(predictionKey);
                if any(~isfinite(yh))
                    error('step16:incompletePredictions','Missing OOF predictions for %s.',predictionKey);
                end
                winMetrics = calc_metrics(y,yh);
                [yRec,yhRec] = aggregate_recordings(y,yh,recordId);
                recMetrics = calc_metrics(yRec,yhRec);
                [subjectIds,subjectAcc] = mwl_aggregate_subject_accuracy(yRec,yhRec,recordId,subject);
                row = table(string(track),string(ver),string(target.name),string(target.model),r, ...
                    winMetrics(1),winMetrics(2),winMetrics(3),winMetrics(4),winMetrics(5), ...
                    recMetrics(1),recMetrics(2),recMetrics(3),recMetrics(4),recMetrics(5), ...
                    numel(y),numel(yRec),mean(subjectAcc),std(subjectAcc),numel(subjectIds), ...
                    'VariableNames',rawNames);
                raw(end+1,:) = row; %#ok<AGROW>
            end
        end
        mwl_log('INFO','track=%s version=%s done elapsed=%.1fmin',track,ver,toc(t0)/60);
    end
    clear predictionBuffers;
end

[G,track,ver,target,model] = findgroups(raw.Track,raw.Version,raw.Target,raw.Model);
summary = table(track,ver,target,model, ...
    splitapply(@(x) mean(x,'omitnan'),raw.WindowAccuracy,G), ...
    splitapply(@(x) std(x,'omitnan'),raw.WindowAccuracy,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.RecordingAccuracy,G), ...
    splitapply(@(x) std(x,'omitnan'),raw.RecordingAccuracy,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.WindowBalancedAccuracy,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.RecordingBalancedAccuracy,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.WindowPrecision,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.WindowRecall,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.WindowF1,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.RecordingPrecision,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.RecordingRecall,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.RecordingF1,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.SubjectAccuracyMean,G), ...
    splitapply(@(x) std(x,'omitnan'),raw.SubjectAccuracyMean,G), ...
    splitapply(@(x) mean(x,'omitnan'),raw.SubjectAccuracySD,G), ...
    splitapply(@max,raw.NumSubjects,G), ...
    'VariableNames',{'Track','Version','Target','Model', ...
    'WindowAccuracyMean','WindowAccuracySD','RecordingAccuracyMean','RecordingAccuracySD', ...
    'WindowBalancedAccuracyMean','RecordingBalancedAccuracyMean', ...
    'WindowPrecisionMean','WindowRecallMean','WindowF1Mean', ...
    'RecordingPrecisionMean','RecordingRecallMean','RecordingF1Mean', ...
    'SubjectAccuracyMean','SubjectAccuracyAcrossRepeatSD','SubjectBetweenSubjectSDMean','NumSubjects'});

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
expected = cfg.nSubjects * numel(cfg.conds);
if height(rows) ~= expected
    error('step16:recordings','Version %s has %d feature files; expected %d.', ...
        versionName,height(rows),expected);
end
if numel(unique(rows.FileName)) ~= expected || ...
        numel(unique(rows.Subject)) ~= cfg.nSubjects
    error('step16:duplicates','Version %s contains duplicate/missing recordings or subjects.',versionName);
end
if any(~ismember(string(rows.Condition),string(cfg.conds)))
    error('step16:conditions','Feature index contains an unknown condition label.');
end
pairKey = string(rows.Subject) + "_" + string(rows.Condition);
if numel(unique(pairKey)) ~= expected
    error('step16:duplicates','Each subject/condition must occur exactly once in version %s.',versionName);
end

Xconn = [];
Xstat = [];
y = [];
subject = [];
recordId = [];
edgeMap = table();
recordCounter = 0;
for i = 1:height(rows)
    f = char(string(rows.OutputFile(i)));
    S = load(f,'Xconn','Xstat','windowMeta','edgeMap');
    if ~all(isfield(S,{'Xconn','Xstat','windowMeta','edgeMap'}))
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
    edgeFields = {'RowChannelIndex','ColumnChannelIndex','RowChannel','ColumnChannel','IsDiagonal'};
    if height(S.edgeMap) ~= cfg.nChannels^2 || ...
            ~all(ismember(edgeFields,S.edgeMap.Properties.VariableNames))
        error('step16:edgeMapSchema','Invalid directed-edge map in %s.',f);
    end
    [expectedRow,expectedColumn] = ndgrid(1:cfg.nChannels,1:cfg.nChannels);
    if ~isequal(double(S.edgeMap.RowChannelIndex(:)),expectedRow(:)) || ...
            ~isequal(double(S.edgeMap.ColumnChannelIndex(:)),expectedColumn(:)) || ...
            ~isequal(string(S.edgeMap.RowChannel(:)),string(cfg.chanNames(expectedRow(:)))) || ...
            ~isequal(string(S.edgeMap.ColumnChannel(:)),string(cfg.chanNames(expectedColumn(:)))) || ...
            ~isequal(logical(S.edgeMap.IsDiagonal(:)),expectedRow(:)==expectedColumn(:))
        error('step16:edgeMapOrder','Directed-edge map order/names do not match the feature-column order in %s.',f);
    end
    winSamples = round(cfg.siftWindowLengthSec*cfg.fs);
    stepSamples = round(cfg.siftWindowStepSec*cfg.fs);
    expectedStarts = (0:36)'*stepSamples + 1;
    expectedEnds = expectedStarts + winSamples - 1;
    expectedCenters = ((expectedStarts-1)+winSamples/2)/cfg.fs;
    if ~isequal(double(S.windowMeta.WindowIndex(:)),(1:37)') || ...
            ~isequal(double(S.windowMeta.StartSample(:)),expectedStarts) || ...
            ~isequal(double(S.windowMeta.EndSample(:)),expectedEnds) || ...
            max(abs(double(S.windowMeta.WindowCenterSec(:))-expectedCenters)) > 1e-6
        error('step16:windowAlignment','Window metadata is not aligned to the expected 6 s / 4 s schedule in %s.',f);
    end
    if size(S.Xconn,2) ~= numel(cfg.bandNames)*cfg.nChannels^2 || ...
            size(S.Xstat,2) ~= numel(cfg.bandNames)*cfg.nChannels*cfg.nFeat
        error('step16:featureCount','Unexpected feature dimensions in %s.',f);
    end
    expectedLabel = double(string(rows.Condition(i)) == "hi");
    if rows.Label(i) ~= expectedLabel || ...
            any(S.windowMeta.Subject ~= rows.Subject(i)) || ...
            any(S.windowMeta.Label ~= rows.Label(i)) || ...
            any(string(S.windowMeta.Condition) ~= string(rows.Condition(i))) || ...
            any(string(S.windowMeta.Version) ~= string(versionName)) || ...
            any(string(S.windowMeta.FileName) ~= string(rows.FileName(i)))
        error('step16:metadata','Window metadata mismatch in %s.',f);
    end
    recordCounter = recordCounter + 1;
    Xconn = [Xconn; double(S.Xconn)]; %#ok<AGROW>
    Xstat = [Xstat; double(S.Xstat)]; %#ok<AGROW>
    y = [y; double(S.windowMeta.Label)]; %#ok<AGROW>
    subject = [subject; double(S.windowMeta.Subject)]; %#ok<AGROW>
    recordId = [recordId; repmat(recordCounter,37,1)]; %#ok<AGROW>
end
if ~isequal(unique(y(:))',[0 1]) || any(~isfinite(Xconn(:))) || any(~isfinite(Xstat(:)))
    error('step16:labelsOrFeatures','Labels must be 0/1 and features finite.');
end
end

function folds = make_track_folds(y,recordId,subject,track,nFold,nRep,seed)
switch track
    case 'window_7fold'
        folds = zeros(numel(y),nRep);
        for r = 1:nRep
            rng(seed + 5000*r);
            cp = cvpartition(y,'KFold',nFold);
            for k = 1:nFold
                folds(test(cp,k),r) = k;
            end
        end
    case 'recording_grouped_7fold'
        folds = make_stratified_group_folds(recordId,y,nFold,nRep,seed);
    case 'subject_grouped_7fold'
        folds = mwl_make_folds(subject,nFold,nRep,seed);
    otherwise
        error('step16:track','Unknown evaluation track: %s.',track);
end
end

function folds = make_stratified_group_folds(groupId,y,nFold,nRep,seed)
u = unique(groupId,'stable');
groupLabel = zeros(numel(u),1);
for g = 1:numel(u)
    labels = unique(y(groupId == u(g)));
    if numel(labels) ~= 1
        error('step16:groupLabel','A recording group contains multiple labels.');
    end
    groupLabel(g) = labels;
end
if any(arrayfun(@(c) sum(groupLabel == c) < nFold,[0 1]))
    error('step16:groupCount','Each class needs at least nFold recording groups.');
end
folds = zeros(numel(y),nRep);
for r = 1:nRep
    rng(seed+r);
    groupFold = zeros(numel(u),1);
    for c = 0:1
        idx = find(groupLabel == c);
        idx = idx(randperm(numel(idx)));
        for j = 1:numel(idx)
            groupFold(idx(j)) = mod(j-1,nFold)+1;
        end
    end
    for g = 1:numel(u)
        folds(groupId == u(g),r) = groupFold(g);
    end
end
end

function [Xtr,Xte,sel] = build_target_features(target,Xconn,Xstat,tr,te,selectedByBand,selectionByBand,cfg)
nCh = cfg.nChannels;
nFeat = cfg.nFeat;
nEdges = nCh*nCh;
nBands = numel(cfg.bandNames);
sel = table(strings(0,1),zeros(0,1),strings(0,1),strings(0,1),zeros(0,1), ...
    'VariableNames',{'Band','EdgeIndex','RowChannel','ColumnChannel','AUC'});

switch target.mode
    case 'stat_band_all'
        statCols = stat_band_columns(target.band,nCh,nFeat,true);
        Xtr = Xstat(tr,statCols);
        Xte = Xstat(te,statCols);

    case 'theta_conn_stat'
        b = target.band;
        connCols = selectedByBand{b};
        statCols = stat_band_columns(b,nCh,nFeat,false);
        Xtr = [Xstat(tr,statCols),Xconn(tr,connCols)];
        Xte = [Xstat(te,statCols),Xconn(te,connCols)];
        sel = selectionByBand{b};

    case {'conn_top150','conn_psd_top150'}
        connCols = [selectedByBand{:}];
        sel = vertcat(selectionByBand{:});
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
    if includePSD, f = 1:nFeat; else, f = 1:(nFeat-1); end
    cols = [cols,base+f]; %#ok<AGROW>
end
end

function cols = psd_columns(nBands,nCh,nFeat)
cols = zeros(1,nBands*nCh);
k = 0;
for b = 1:nBands
    for c = 1:nCh
        k = k+1;
        cols(k) = (b-1)*nCh*nFeat + (c-1)*nFeat + nFeat;
    end
end
end

function [chosen,edgeIdx,selectedAuc] = select_top_edges(X,y,bandCols,edgeMap,topK,recordId,subject,track,nFold,seed)
% For each edge, estimate a univariate LDA score out-of-fold within the
% outer training set, then rank by the resulting cross-validated AUC.
valid = find(~edgeMap.IsDiagonal);
if size(X,2) ~= height(edgeMap)
    error('step16:edgeCount','Connectivity columns and edge map do not match.');
end
X = double(X(:,valid));
innerFolds = make_track_folds(y,recordId,subject,track,nFold,1,seed);
foldAuc = nan(nFold,size(X,2));
for k = 1:nFold
    va = innerFolds(:,1) == k;
    tr = ~va;
    ytr = y(tr);
    yva = y(va);
    if numel(unique(ytr)) ~= 2 || numel(unique(yva)) ~= 2
        error('step16:innerFold','Inner LDA train/validation fold lacks both classes.');
    end
    Xtr = X(tr,:);
    Xva = X(va,:);
    n0 = sum(ytr == 0);
    n1 = sum(ytr == 1);
    mu0 = mean(Xtr(ytr == 0,:),1);
    mu1 = mean(Xtr(ytr == 1,:),1);
    v0 = var(Xtr(ytr == 0,:),0,1);
    v1 = var(Xtr(ytr == 1,:),0,1);
    pooled = ((n0-1)*v0 + (n1-1)*v1) / max(n0+n1-2,1);
    delta = mu1-mu0;
    good = isfinite(pooled) & pooled > 1e-12 & abs(delta) > 1e-12;
    score = zeros(size(Xva));
    score(:,good) = (Xva(:,good)-0.5*(mu0(good)+mu1(good))) .* ...
        (delta(good)./pooled(good)) + log(n1/n0);
    foldAuc(k,:) = rank_auc(score,yva);
end
if any(~isfinite(foldAuc(:)))
    error('step16:aucScores','Inner LDA did not produce finite fold-wise AUC values.');
end
% Average the seven within-fold AUCs; do not pool scores from differently
% scaled fold-specific LDA models into one global ranking.
auc = mean(foldAuc,1);
[~,ord] = sort(auc,'descend');
k = min(topK,numel(ord));
ord = ord(1:k);
edgeIdx = valid(ord);
chosen = bandCols(edgeIdx);
selectedAuc = auc(ord);
end

function auc = rank_auc(scores,y)
R = zeros(size(scores));
for j = 1:size(scores,2)
    R(:,j) = tiedrank(scores(:,j));
end
n1 = sum(y == 1);
n0 = sum(y == 0);
auc = (sum(R(y == 1,:),1)-n1*(n1+1)/2)/(n1*n0);
end

function T = selection_table(band,edgeIdx,auc,edgeMap)
T = table(repmat(string(band),numel(edgeIdx),1),edgeIdx(:), ...
    edgeMap.RowChannel(edgeIdx),edgeMap.ColumnChannel(edgeIdx),auc(:), ...
    'VariableNames',{'Band','EdgeIndex','RowChannel','ColumnChannel','AUC'});
end

function [yRec,yhRec] = aggregate_recordings(y,yh,recordId)
u = unique(recordId,'stable');
yRec = zeros(numel(u),1);
yhRec = zeros(numel(u),1);
for i = 1:numel(u)
    idx = recordId == u(i);
    labels = unique(y(idx));
    if numel(labels) ~= 1
        error('step16:recordingLabels','A recording has inconsistent true labels.');
    end
    yRec(i) = labels;
    yhRec(i) = mode(yh(idx));
end
end

function m = calc_metrics(y,yh)
if numel(y) ~= numel(yh) || any(~isfinite(yh)) || ...
        ~isequal(unique(y(:))',[0 1]) || any(~ismember(yh,[0 1]))
    error('step16:metrics','Cannot calculate metrics from incomplete or invalid predictions.');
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
