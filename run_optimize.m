function summary = run_optimize(phase)
% Compare fixed references with grouped, nested model selection.
if nargin==0, phase = 1; end
validateattributes(phase,{'numeric'},{'scalar','integer','>=',1,'<=',2});
cfg = setup_project(false);
old = rng;
restore = onCleanup(@() rng(old));
file = fullfile(cfg.resultsDir,sprintf('features_%s.mat',cfg.tag));
mwl_require_file(file,'step4_features');
D = load(file,'FA','FB','meta','featNames');
y = double(D.meta.Label(:));
id = double(D.meta.Subject(:));
n = numel(id);
expected = repmat((1:cfg.nSubjects)',2,1);
assert(isequal(sortrows([id y]),sortrows([expected repelem([0;1],cfg.nSubjects)])), ...
    'Expected one low and one high recording per subject.');
assert(isequal(string(D.featNames(:))',mwl_feature_names(cfg)), 'Feature schema mismatch.');
assert(isequal(size(D.FA),[n numel(D.featNames)]) && isequal(size(D.FA),size(D.FB)) ...
    && all(isfinite(D.FA(:))) && all(isfinite(D.FB(:))), 'Invalid feature matrix.');
[X,names,kind] = candidates(D,cfg);
previous = numel(names);
if phase==2
    [X,names,kind] = extend_bank(X,names,kind,D,cfg,file);
end
outer = mwl_make_folds(id,cfg.nFold,cfg.nRep,cfg.seed);
u = unique(id);
rng(cfg.seed,'twister');
held = u(randperm(numel(u),round(0.30*numel(u))));
tracks = ["nested";"holdout"];
methods = ["A_all_NN","A_gamma_NN","B_gamma_NN","selected","vote3"];
if phase==2, methods = [methods,"phase1","A_spectral_linear"]; end
scores = cell(2,1);
predictions = cell(2,1);
choices = cell(2,1);
for t = 1:2
    if t == 1
        folds = outer;
        K = cfg.nFold;
        innerK = 4;
    else
        folds = double(ismember(id,held));
        K = 1;
        innerK = 7;
    end
    R = size(folds,2);
    out = nan(n,numel(methods),R);
    details = cell(K*R,1);
    rows = cell(R,1);
    for r = 1:R
        for k = 1:K
            te = folds(:,r)==k;
            tr = ~te;
            assert(isempty(intersect(id(tr),id(te))),'Outer subject overlap.');
            seed = cfg.seed + 10000*r + 1000*k;
            inner = mwl_make_folds(id(tr),innerK,1,seed);
            idx = find(tr);
            hit = zeros(numel(names),1);
            for j = 1:innerK
                a = idx(inner~=j);
                b = idx(inner==j);
                assert(isempty(intersect(id(a),id(b))),'Inner subject overlap.');
                for m = 1:numel(names)
                    p = fit_one(X{m}(a,:),y(a),X{m}(b,:),kind(m),seed+10*j);
                    hit(m) = hit(m)+sum(p==y(b));
                end
            end
            [~,order] = sort(hit,'descend');
            top = order(1:3);
            q = zeros(nnz(te),3);
            for j = 1:3
                m = top(j);
                q(:,j) = fit_one(X{m}(tr,:),y(tr),X{m}(te,:),kind(m),seed);
            end
            % Same seeds as Step 5 for all/NN and gamma/NN.
            for m = 1:3
                out(te,m,r) = fit_one(X{m}(tr,:),y(tr),X{m}(te,:),kind(m),seed);
            end
            out(te,4,r) = q(:,1);
            out(te,5,r) = double(sum(q,2)>=2);
            if phase==2
                [~,prior] = max(hit(1:previous));
                fixed = find(names=="A_spectral_linear",1);
                out(te,6,r) = fit_one(X{prior}(tr,:),y(tr),X{prior}(te,:),kind(prior),seed);
                out(te,7,r) = fit_one(X{fixed}(tr,:),y(tr),X{fixed}(te,:),kind(fixed),seed);
            end
            N = numel(names);
            details{(r-1)*K+k} = table(repmat(r,N,1),repmat(k,N,1),names, ...
                100*hit/nnz(tr),order(1)==(1:N)',ismember((1:N)',top), ...
                'VariableNames',{'Repeat','Fold','Candidate','InnerAccuracy','Selected','Vote'});
            fprintf('[opt] %s rep=%d/%d fold=%d/%d selected=%s\n',tracks(t),r,R,k,K,names(top(1)));
        end
        use = folds(:,r)>0;
        assert(all(isfinite(out(use,:,r)),'all'),'Incomplete predictions.');
        rows{r} = [table(id(use),y(use),repmat(r,nnz(use),1),folds(use,r), ...
            'VariableNames',{'Subject','Label','Repeat','Fold'}), ...
            array2table(out(use,:,r),'VariableNames',cellstr(methods))];
    end
    choices{t} = vertcat(details{:});
    predictions{t} = vertcat(rows{:});
    scores{t} = evaluate(predictions{t},methods,tracks(t));
end
summary = vertcat(scores{:});
folder = fullfile(cfg.resultsDir,['optimization_' cfg.tag]);
if phase==2
    folder = fullfile(cfg.resultsDir,['optimization_v2_' cfg.tag]);
    summary.VsPhase1PP = zeros(height(summary),1);
    for j = 1:numel(tracks)
        rows = summary.Track==tracks(j);
        summary.VsPhase1PP(rows) = summary.Accuracy(rows)-summary.Accuracy(rows & summary.Method=="phase1");
    end
end
if ~isfolder(folder), mkdir(folder); end
for t = 1:2
    writetable(predictions{t},fullfile(folder,tracks(t)+"_predictions.csv"));
    writetable(choices{t},fullfile(folder,tracks(t)+"_selection.csv"));
end
if phase==2
    P = predictions{1};
    bySubject = @(p) 100*accumarray(P.Subject,double(p==P.Label),[],@mean);
    A = bySubject(P.phase1);
    B = bySubject(P.selected);
    paired = table(u,A,B,B-A,'VariableNames',{'Subject','Phase1','Phase2','DeltaPP'});
    writetable(paired,fullfile(folder,'paired_subjects.csv'));
    fprintf('[opt] subjects improved=%d tied=%d worse=%d\n',sum(B>A),sum(B==A),sum(B<A));
end
writetable(summary,fullfile(folder,'summary.csv'));
disp(summary);
fprintf('[opt] complete: %s\n',folder);
end

function [X,names,kind] = candidates(D,cfg)
% All transforms here operate independently on each recording.
width = cfg.nChannels*cfg.nFeat;
g = 4*width+(1:width);
X = {D.FA,D.FA(:,g),D.FB(:,g)};
names = ["A_all_NN";"A_gamma_NN";"B_gamma_NN"];
kind = ["original";"gamma";"gamma"];
for v = ["A","B"]
    F = D.(char("F"+v));
    power = F(:,11:11:end);
    assert(all(power(:)>=0),'Negative Welch power.');
    total = sum(reshape(power,size(F,1),cfg.nChannels,5),3);
    relative = power ./ max(repmat(total,1,5),eps);
    spectral = [log(max(power,eps)),relative,F(:,9:11:end),F(:,10:11:end)];
    keep = ~ismember(mod(0:size(F,2)-1,11)+1,[1 2 3 6]);
    compact = [F(:,keep),relative];
    X = [X,{F(:,g),F(:,g),compact,compact,spectral,spectral,relative}]; %#ok<AGROW>
    options = ["gamma_regNN";"gamma_linear";"compact_top150";"compact_rbf"; ...
        "spectral_linear";"spectral_regNN";"relative_linear"];
    names = [names;v+"_"+options]; %#ok<AGROW>
    kind = [kind;"regNN";"linear";"top150";"rbf";"linear";"regNN";"linear"]; %#ok<AGROW>
end
end

function p = fit_one(A,y,B,kind,seed)
if kind=="original" || kind=="gamma"
    rng(seed+100*(5+double(kind=="original"))+2,'twister');
    p = mwl_train_predict('NN',A,y,B);
else
    rng(seed+502,'twister');
    keep = std(A,0,1)>1e-10;
    A = A(:,keep);
    B = B(:,keep);
    assert(~isempty(A),'No varying features in training fold.');
    mu = mean(A,1);
    sd = std(A,0,1);
    A = (A-mu)./sd;
    B = (B-mu)./sd;
    if kind=="top150"
        ranks = tiedrank(A);
        n1 = sum(y==1);
        auc = (sum(ranks(y==1,:),1)-n1*(n1+1)/2)/(n1*sum(y==0));
        [~,ix] = sort(abs(auc-0.5),'descend');
        ix = ix(1:min(150,numel(ix)));
        A = A(:,ix);
        B = B(:,ix);
    end
    if kind=="mrmr" || kind=="relief"
        if kind=="mrmr"
            rank = fscmrmr(A,y);
        else
            rank = relieff(A,y,3,'method','classification');
        end
        cols = rank(1:min(24,numel(rank)));
        A = A(:,cols);
        B = B(:,cols);
    end
    d = size(A,2);
    switch kind
        case "smallNN"
            model = fitcnet(A,y,'LayerSizes',[16 4],'Lambda',0.05,'IterationLimit',500);
        case {"weakC","strongC"}
            C = 0.1;
            if kind=="strongC", C = 10; end
            model = fitcsvm(A,y,'KernelFunction','linear','BoxConstraint',C/d);
        case {"wide","narrow"}
            scale = 2;
            if kind=="narrow", scale = 0.5; end
            model = fitcsvm(A,y,'KernelFunction','gaussian','KernelScale',scale*sqrt(d),'BoxConstraint',4);
        case "regNN"
            model = fitcnet(A,y,'LayerSizes',10,'Lambda',0.01,'IterationLimit',500);
        case "rbf"
            model = fitcsvm(A,y,'KernelFunction','gaussian','KernelScale',sqrt(size(A,2)), ...
                'BoxConstraint',1);
        otherwise
            model = fitcsvm(A,y,'KernelFunction','linear','BoxConstraint',1/size(A,2));
    end
    p = predict(model,B);
end
assert(all(ismember(p,[0 1])),'Invalid predictions for %s',kind);
end

function T = evaluate(P,methods,track)
y = P.Label;
ref = P.A_all_NN==y;
values = zeros(numel(methods),5);
for j = 1:numel(methods)
    p = P.(methods(j));
    tp = sum(p==1 & y==1);
    precision = tp/max(sum(p==1),1);
    recall = tp/sum(y==1);
    acc = mean(p==y);
    values(j,:) = 100*[acc precision recall 2*precision*recall/max(precision+recall,eps) acc-mean(ref)];
end
T = [table(repmat(track,numel(methods),1),methods','VariableNames',{'Track','Method'}), ...
    array2table(values,'VariableNames',{'Accuracy','Precision','Recall','F1','DeltaPP'})];
end

function [X,names,kind] = extend_bank(X,names,kind,D,cfg,file)
n = height(D.meta);
base = dir(file);
for i = 1:n
    filename = sprintf('sub%02d_%s.txt',D.meta.Subject(i),cfg.conds{D.meta.Label(i)+1});
    assert(strcmp(string(D.meta.FileName(i)),filename),'Feature metadata mismatch: %s',filename);
    path = fullfile(cfg.cacheDir,[filename(1:end-4) '.mat']);
    mwl_require_file(path,'step3_preprocess');
    entry = dir(path);
    assert(entry.datenum<=base.datenum,'Cache newer than features. Rerun step4_features.');
    L = load(path,'dataA','dataB','info');
    assert(isequal(L.info.cacheConfig.chanNames,cfg.chanNames) && ...
        L.info.cacheConfig.fs==cfg.fs,'Unexpected EEG cache settings.');
    for j = 1:2
        if j==1, signal = L.dataA; else, signal = L.dataB; end
        [s,r,g] = mwl_window_bank(cfg,signal);
        if i==1 && j==1
            S = zeros(n,numel(s),2);
            R = zeros(n,numel(r),2);
            G = zeros(n,numel(g),2);
        end
        S(i,:,j) = s;
        R(i,:,j) = r;
        G(i,:,j) = g;
    end
    if mod(i,8)==0, fprintf('[opt] windows %d/%d\n',i,n); end
end
for j = 1:2
    versions = ["A","B"];
    v = versions(j);
    spectral = X{find(names==v+"_spectral_linear",1)};
    fused = [spectral S(:,:,j) R(:,:,j)];
    relative = S(:,(1:5*cfg.nChannels)+10*cfg.nChannels,j);
    bank = {spectral,spectral,spectral,spectral,S(:,:,j),R(:,:,j),fused,fused, ...
            G(:,:,j),G(:,:,j),relative,relative};
    labels = ["spectral_C01";"spectral_C10";"spectral_rbf2";"spectral_rbf05"; ...
        "window";"ratios";"fusion";"fusion_rbf";"filtered_gamma_NN"; ...
        "filtered_gamma_smallNN";"window_mrmr";"window_relief"];
    X = [X bank]; %#ok<AGROW>
    names = [names;v+"_"+labels]; %#ok<AGROW>
    kind = [kind;"weakC";"strongC";"wide";"narrow";"linear";"linear"; ...
        "linear";"rbf";"gamma";"smallNN";"mrmr";"relief"]; %#ok<AGROW>
end
end
