function folds = mwl_make_folds(subj, nFold, nRep, seed)
% Subject-wise fold ids (n x nRep): both recordings of a subject share one fold.
% Each repeat uses its own shuffle (seed + repeat), so the splits are reproducible.
if ~isnumeric(subj) || isempty(subj) || any(~isfinite(subj(:)))
    error('mwl:folds:subjects','Subject IDs must be a nonempty finite numeric vector.');
end
if ~isscalar(nFold) || ~isfinite(nFold) || nFold < 2 || nFold ~= round(nFold) || ...
        ~isscalar(nRep) || ~isfinite(nRep) || nRep < 1 || nRep ~= round(nRep)
    error('mwl:folds:counts','nFold must be an integer >=2 and nRep a positive integer.');
end
u = unique(subj);
if numel(u) < nFold
    error('mwl:folds:groups','Need at least nFold distinct subjects; found %d for %d folds.',numel(u),nFold);
end
folds = zeros(numel(subj), nRep);
for r = 1:nRep
    rng(seed + r);
    p = u(randperm(numel(u)));
    for k = 1:numel(p)
        folds(subj == p(k), r) = mod(k - 1, nFold) + 1;
    end
end
end
