function score = mwl_mvar_oos_score(AR,trainData,testData)
% Score a VAR model on a chronological holdout using one-step-ahead forecasts.
% Observed past test samples may be used as lags; the current/future target
% samples are never used to generate their own predictions.

if ~isnumeric(AR) || ~isreal(AR) || ~ismatrix(AR) || ...
        ~isnumeric(trainData) || ~isnumeric(testData) || ...
        ~ismatrix(trainData) || ~ismatrix(testData) || ...
        ~isreal(trainData) || ~isreal(testData)
    error('mwl:oos:scoreType','AR and data must be real numeric matrices.');
end
nChannels = size(trainData,1);
if nChannels < 1 || size(testData,1) ~= nChannels || isempty(testData) || ...
        isempty(trainData) || size(AR,1) ~= nChannels || ...
        mod(size(AR,2),nChannels) ~= 0
    error('mwl:oos:scoreSize','Incompatible AR, train and test dimensions.');
end
if any(~isfinite(AR(:))) || any(~isfinite(trainData(:))) || any(~isfinite(testData(:)))
    error('mwl:oos:scoreFinite','AR and train/test data must be finite.');
end

modelOrder = size(AR,2)/nChannels;
if modelOrder < 1 || modelOrder ~= round(modelOrder)
    error('mwl:oos:modelOrder','VAR model order must be a positive integer.');
end
nTrain = size(trainData,2);
nTest = size(testData,2);
if nTrain <= modelOrder
    error('mwl:oos:trainLength','Training segment is shorter than the VAR order.');
end
trainScale = std(trainData,0,2);
if any(~isfinite(trainScale)) || any(trainScale <= eps)
    error('mwl:oos:trainScale','Training scale is zero or invalid.');
end

allData = [trainData,testData];
prediction = zeros(nChannels,nTest);
for k = 1:nTest
    currentIndex = nTrain + k;
    estimate = zeros(nChannels,1);
    for lag = 1:modelOrder
        coefficientBlock = AR(:,(lag-1)*nChannels+(1:nChannels));
        estimate = estimate + coefficientBlock*allData(:,currentIndex-lag);
    end
    prediction(:,k) = estimate;
end

residual = testData - prediction;
channelRMSE = sqrt(mean(residual.^2,2));
baselineChannelRMSE = sqrt(mean(testData.^2,2));
score = struct( ...
    'modelOrder',modelOrder, ...
    'nTrain',nTrain, ...
    'nTest',nTest, ...
    'testNRMSE',mean(channelRMSE./trainScale), ...
    'baselineNRMSE',mean(baselineChannelRMSE./trainScale), ...
    'relativeImprovement',1-mean(channelRMSE./trainScale) / ...
        max(mean(baselineChannelRMSE./trainScale),eps), ...
    'channelNRMSE',channelRMSE./trainScale, ...
    'baselineChannelNRMSE',baselineChannelRMSE./trainScale);
end
