function [trainData,testData,meta] = mwl_mvar_oos_prepare(trainRaw,testRaw)
% Prepare a chronological holdout without using test-set statistics.
% Order matches the project's SIFT window preprocessing: time normalization,
% followed by linear detrending. The transform is fitted on train only and
% then applied unchanged to the held-out samples. No taper is used here:
% this helper is for one-step-ahead prediction, not the final SIFT fit.

if ~isnumeric(trainRaw) || ~isnumeric(testRaw) || ~ismatrix(trainRaw) || ...
        ~ismatrix(testRaw) || ~isreal(trainRaw) || ~isreal(testRaw)
    error('mwl:oos:inputType','Training and test data must be real numeric matrices.');
end
if isempty(trainRaw) || isempty(testRaw) || size(trainRaw,1) ~= size(testRaw,1)
    error('mwl:oos:inputSize','Train/test data must be non-empty and have matching channel counts.');
end
if size(trainRaw,2) < 3 || any(~isfinite(trainRaw(:))) || any(~isfinite(testRaw(:)))
    error('mwl:oos:nonFinite','Training data need at least three samples and all values must be finite.');
end

trainRaw = double(trainRaw);
testRaw = double(testRaw);
nChannels = size(trainRaw,1);
nTrain = size(trainRaw,2);
nTest = size(testRaw,2);

% SIFT's temporal normalization uses each channel's sample mean and std.
% Estimate them on train only to prevent information leakage.
trainMean = mean(trainRaw,2);
trainScale = std(trainRaw,0,2);
if any(~isfinite(trainScale)) || any(trainScale <= eps)
    error('mwl:oos:constantChannel','A training channel has zero or invalid variance.');
end
trainZ = bsxfun(@rdivide,bsxfun(@minus,double(trainRaw),trainMean),trainScale);
testZ = bsxfun(@rdivide,bsxfun(@minus,double(testRaw),trainMean),trainScale);

% Fit a linear trend on the training segment and extrapolate that same
% trend into the test segment; never detrend train and test independently.
tTrain = (0:nTrain-1)' / max(nTrain-1,1);
tTest = (nTrain:nTrain+nTest-1)' / max(nTrain-1,1);
designTrain = [ones(nTrain,1),tTrain];
trendCoefficients = designTrain \ trainZ';
trainData = (trainZ' - designTrain*trendCoefficients)';
testData = (testZ' - [ones(nTest,1),tTest]*trendCoefficients)';

if ~isequal(size(trainData),[nChannels nTrain]) || ...
        ~isequal(size(testData),[nChannels nTest]) || ...
        any(~isfinite(trainData(:))) || any(~isfinite(testData(:)))
    error('mwl:oos:transform','Train-only preprocessing produced invalid output.');
end

meta = struct( ...
    'normalizationMean',trainMean, ...
    'normalizationScale',trainScale, ...
    'linearTrendCoefficients',trendCoefficients, ...
    'nTrain',nTrain, ...
    'nTest',nTest, ...
    'transform','train-only time z-score then train-fitted linear detrend; no taper');
end
