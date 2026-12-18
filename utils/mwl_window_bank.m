function [spectrum,ratios,gamma] = mwl_window_bank(cfg,D)
% One row per recording. Filter before windowing to limit edge artifacts.
x = double(D.');
assert(isequal(size(x),[cfg.nSamples cfg.nChannels]) && all(isfinite(x(:))), ...
    'Invalid cached EEG shape or values.');
n = round(cfg.siftWindowLengthSec*cfg.fs);
hop = round(cfg.siftWindowStepSec*cfg.fs);
starts = 1:hop:(size(x,1)-n+1);
assert(~isempty(starts),'Recording shorter than a window.');
ix = (0:n-1)' + starts;
W = numel(starts);
C = cfg.nChannels;
P = zeros(W,C,5);
for b = 1:5
    [z,p,k] = butter(4,cfg.bandEdgesHz(b,:)/(cfg.fs/2),'bandpass');
    [sos,g] = zp2sos(z,p,k);
    f = filtfilt(sos,g,x);
    segments = reshape(f(ix(:),:),n,W*C);
    P(:,:,b) = reshape(var(segments,0,1),W,C);
end
lp = log(max(P,eps));
relative = P./max(sum(P,3),eps);
pool = @(v) [reshape(median(v,1),1,[]) reshape(iqr(v,1),1,[])];
spectrum = [pool(lp),pool(relative)];
r = cat(3,lp(:,:,2)-lp(:,:,3),lp(:,:,4)-lp(:,:,3), ...
    lp(:,:,4)-log(max(P(:,:,2)+P(:,:,3),eps)),lp(:,:,5)-lp(:,:,3));
ratios = pool(r);
% Gamma statistics and Welch power on the original channel.
s = segments;
v = max(var(s,0,1),eps);
dv = max(var(diff(s,1,1),0,1),eps);
mob = sqrt(dv./v);
comp = sqrt(max(var(diff(s,2,1),0,1),0)./dv)./mob;
win = hamming(cfg.welchWin);
[ps,hz] = pwelch(s,win,cfg.welchOvlp,cfg.welchWin,cfg.fs);
q = ps./max(sum(ps,1),eps);
entropy = -sum(q.*log2(max(q,eps)),1)/log2(size(q,1));
raw = reshape(x(ix(:),:),n,W*C);
ps = pwelch(raw,win,cfg.welchOvlp,cfg.welchWin,cfg.fs);
mask = hz>=cfg.bandEdgesHz(5,1) & hz<=cfg.bandEdgesHz(5,2);
bp = sum(ps(mask,:),1)*(hz(2)-hz(1));
stats = [mean(s,1);sqrt(v);v;kurtosis(s,1,1);skewness(s,1,1); ...
    mob;comp;entropy;0.5*log(2*pi*exp(1)*v);bp];
stats(4:5,var(s,0,1)<=eps) = 0;
gamma = reshape(median(reshape(stats,10,W,C),2),1,[]);
assert(all(isfinite([spectrum ratios gamma])),'Nonfinite window features.');
end
