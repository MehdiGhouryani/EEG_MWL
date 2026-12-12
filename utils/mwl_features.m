function row = mwl_features(cfg, D)
% D: channels x samples. Returns 1 x (bands * channels * features), band-major.
% Per channel and band: 10 statistical features + Welch band power (PSD).
D   = double(D);
nCh = size(D, 1);
nB  = numel(cfg.bandNames);
nF  = cfg.nFeat;
row = zeros(1, nB * nCh * nF);
win = hamming(cfg.welchWin);

for c = 1:nCh
    x = D(c, :);
    [coef, len] = wavedec(x, 4, 'db4');
    sig = {wrcoef('a', coef, len, 'db4', 4), ...     % delta (A4)
           wrcoef('d', coef, len, 'db4', 4), ...     % theta (D4)
           wrcoef('d', coef, len, 'db4', 3), ...     % alpha (D3)
           wrcoef('d', coef, len, 'db4', 2), ...     % beta  (D2)
           wrcoef('d', coef, len, 'db4', 1)};        % gamma (D1)
    [pxx, fr] = pwelch(x, win, cfg.welchOvlp, cfg.welchWin, cfg.fs);
    for b = 1:nB
        idx = (b - 1) * nCh * nF + (c - 1) * nF + (1:nF);
        row(idx) = band_features(cfg, sig{b}, pxx, fr, cfg.bandEdgesHz(b, :), win);
    end
end
end

function f = band_features(cfg, s, pxx, fr, edge, win)
% Statistics of one DWT band signal plus Welch power of the channel in a band.
v    = var(s);
ds   = diff(s);
dds  = diff(ds);
vSafe = max(v, eps);
vDiff = var(ds);
if v <= eps
    krt = 0;
    skw = 0;
else
    krt = kurtosis(s);
    skw = skewness(s);
end
mob = sqrt(max(vDiff,0) / vSafe);               % Hjorth mobility
if vDiff <= eps || mob <= eps
    comp = 0;
else
    comp = sqrt(max(var(dds),0) / vDiff) / mob; % Hjorth complexity
end
ps   = pwelch(s, win, cfg.welchOvlp, cfg.welchWin, cfg.fs);
ps   = max(double(ps),0);
pn   = ps / max(sum(ps),eps);
se   = -sum(pn .* log2(pn + eps)) / log2(max(numel(pn),2)); % spectral entropy
de   = 0.5 * log(2 * pi * exp(1) * vSafe);      % Gaussian differential entropy with variance floor
if edge(2) == cfg.bandEdgesHz(end,2)
    sel = fr >= edge(1) & fr <= edge(2);        % include the final upper edge (45 Hz)
else
    sel = fr >= edge(1) & fr < edge(2);         % half-open bands avoid double-counting boundaries
end
bp   = sum(pxx(sel)) * (fr(2) - fr(1));         % band power (PSD)
% hjAct equals variance by definition; retained for the historical 11-feature schema.
f = [mean(s), std(s), v, krt, skw, v, mob, comp, se, de, bp];
end
