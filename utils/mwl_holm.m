function padj = mwl_holm(p)
% Holm step-down adjustment of a vector of p-values (monotone, capped at 1).
p = p(:);
[ps, ord] = sort(p);
m = numel(ps);
adj = zeros(m, 1);
run = 0;
for i = 1:m
    run = max(run, min(1, (m - i + 1) * ps(i)));
    adj(i) = run;
end
padj = zeros(m, 1);
padj(ord) = adj;
end
