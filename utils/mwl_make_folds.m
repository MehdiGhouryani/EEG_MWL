function folds = mwl_make_folds(subj, nFold, nRep, seed)
% Subject-wise fold ids (n x nRep): both recordings of a subject share one fold.
% Each repeat uses its own shuffle (seed + repeat), so the splits are reproducible.
u = unique(subj);
folds = zeros(numel(subj), nRep);
for r = 1:nRep
    rng(seed + r);
    p = u(randperm(numel(u)));
    for k = 1:numel(p)
        folds(subj == p(k), r) = mod(k - 1, nFold) + 1;
    end
end
end
