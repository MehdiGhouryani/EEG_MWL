function a = mwl_subject_acc(pred, y, subj, sets)
% Per-subject accuracy (%) averaged over the given feature sets, all models and repeats.
% pred: recordings x sets x models x repeats (NaN = failed fit).
pr  = pred(:, sets, :, :);
ok  = double(pr == y);
ok(isnan(pr)) = NaN;
ok  = mean(ok, 4, 'omitnan');
rec = mean(reshape(ok, size(ok, 1), []), 2, 'omitnan');
u = unique(subj);
a = zeros(numel(u), 1);
for k = 1:numel(u)
    a(k) = 100 * mean(rec(subj == u(k)), 'omitnan');
end
end
