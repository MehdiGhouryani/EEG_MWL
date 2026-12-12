function yhat = mwl_train_predict(name, Xtr, ytr, Xte)
% Z-score with training statistics, fit one model, predict the test rows.
% Returns NaN predictions if fitting fails.
yhat = nan(size(Xte, 1), 1);
try
    if any(~isfinite(Xtr(:))) || any(~isfinite(Xte(:)))
        error('Non-finite values found in train/test features.');
    end
    if numel(unique(ytr)) ~= 2
        error('Training labels must contain both classes.');
    end
    keep = std(Xtr, 0, 1) > 1e-10;               % drop constant columns
    if ~any(keep)
        error('All training features are constant; no model can be fitted.');
    end
    mu   = mean(Xtr(:, keep), 1);
    sd   = std(Xtr(:, keep), 0, 1);
    Xtr  = (Xtr(:, keep) - mu) ./ sd;
    Xte  = (Xte(:, keep) - mu) ./ sd;
    switch name
        case 'SVM'     % linear kernel
            mdl = fitcsvm(Xtr, ytr, 'KernelFunction', 'linear');
        case 'NN'      % two hidden layers of 10 units (bilayered preset)
            mdl = fitcnet(Xtr, ytr, 'LayerSizes', [10 10], ...
                'Activations', 'relu', 'IterationLimit', 1000);
        case 'DT'
            mdl = fitctree(Xtr, ytr);
        case 'KNN'
            mdl = fitcknn(Xtr, ytr, 'NumNeighbors', 5);
        case 'LDA'
            mdl = fitcdiscr(Xtr, ytr, 'DiscrimType', 'pseudoLinear');
        case 'EL'      % bagged trees
            mdl = fitcensemble(Xtr, ytr, 'Method', 'Bag', 'NumLearningCycles', 30);
        case 'NB'
            mdl = fitcnb(Xtr, ytr);
        otherwise
            error('Unknown model: %s', name);
    end
    yhat = predict(mdl, Xte);
catch ME
    mwl_log('WARN', 'model=%s fit failed where=%s msg=%s', name, ...
        mwl_err_where(ME), ME.message);
end
end
