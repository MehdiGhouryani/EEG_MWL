function smoke_test_v7()
% Quick check of the shared helpers used by steps 5 and 9 to 11 (about 30 s).
% Works on random data and writes nothing to results.
cfg = setup_project(true);
rng(1);

A   = 10 * randn(cfg.nChannels, 60 * cfg.fs) + 4200;
EEG = mwl_make_eeg(cfg, A);
E   = mwl_filter_copy(cfg, EEG);
[M, Minv, pEye, nEye] = mwl_ica_fit(cfg, E);
assert(isequal(size(M), [cfg.nIC, cfg.nChannels]), 'ICA: unmixing size');
assert(isequal(size(Minv), [cfg.nChannels, cfg.nIC]), 'ICA: mixing size');
assert(numel(pEye) == cfg.nIC && nEye == sum(pEye >= cfg.eyeThresh), 'ICA: Eye count');

subj = repelem((1:12)', 2);
folds = mwl_make_folds(subj, 4, 2, 1);
for s = 1:12
    assert(numel(unique(folds(subj == s, 1))) == 1, 'folds: subject split across folds');
end

pred = rand(24, 2, 3, 2) > 0.5;
y    = double(repmat([0; 1], 12, 1));
a    = mwl_subject_acc(pred, y, subj, 1:2);
assert(numel(a) == 12, 'subject accuracy: wrong length');

assert(abs(sum(mwl_holm([0.01 0.04 0.03 0.005])) - 0.17) < 1e-9, 'Holm: wrong adjustment');

fprintf('SMOKE TEST v7 PASSED\n');
end
