function [M, Minv, pEye, nEye] = mwl_ica_fit(cfg, Ecopy)
% Extended infomax ICA (PCA to cfg.nIC components) followed by ICLabel.
% M = icaweights * icasphere maps channels to components; Minv is its pseudo-inverse.
rng(cfg.seed);
Ecopy = mwl_quiet(@pop_runica, Ecopy, 'icatype', 'runica', 'extended', 1, 'pca', cfg.nIC);
Ecopy = mwl_quiet(@pop_iclabel, Ecopy, 'default');
cls  = Ecopy.etc.ic_classification.ICLabel.classes;
P    = Ecopy.etc.ic_classification.ICLabel.classifications;
pEye = P(:, strcmpi(cls, 'Eye'));
M    = Ecopy.icaweights * Ecopy.icasphere;
Minv = pinv(M);
nEye = sum(pEye >= cfg.eyeThresh);
end
