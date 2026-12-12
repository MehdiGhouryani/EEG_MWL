function [W, starts] = mwl_segment_windows(X, fs, winSec, stepSec)
% Segment a channels x samples matrix into overlapping windows.
% W is channels x windowSamples x nWindows; starts are 1-based sample indices.
if ndims(X) ~= 2
    error('mwl:windowInput', 'X must be a 2-D channels x samples matrix.');
end
winExact = winSec * fs;
stepExact = stepSec * fs;
winN = round(winExact);
stepN = round(stepExact);
if abs(winExact - winN) > 1e-9 || abs(stepExact - stepN) > 1e-9 || ...
        winN < 1 || stepN < 1
    error('mwl:windowRate', 'Window and step durations must map to integer sample counts.');
end
nSamples = size(X, 2);
if nSamples < winN
    error('mwl:windowShort', 'Recording has %d samples; a full window needs %d.', nSamples, winN);
end
starts = 1:stepN:(nSamples - winN + 1);
W = zeros(size(X, 1), winN, numel(starts), 'like', X);
for k = 1:numel(starts)
    ix = starts(k):(starts(k) + winN - 1);
    W(:, :, k) = X(:, ix);
end
end
