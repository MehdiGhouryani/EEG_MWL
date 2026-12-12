function [subjectIds, subjectAccuracy] = mwl_aggregate_subject_accuracy(yRec, yhRec, recordId, subject)
% Aggregate recording-level predictions into one accuracy per subject.
% Each recording contributes one binary correctness value after window-level
% majority vote. Subjects are weighted equally regardless of recording count.
recordId = recordId(:);
subject = subject(:);
yRec = yRec(:);
yhRec = yhRec(:);
if numel(recordId) ~= numel(subject) || numel(yRec) ~= numel(yhRec)
    error('mwl:subjectMetrics:shape','Input vectors have inconsistent lengths.');
end
if any(~isfinite(yRec)) || any(~isfinite(yhRec)) || ...
        any(~ismember(yRec,[0 1])) || any(~ismember(yhRec,[0 1]))
    error('mwl:subjectMetrics:labels','Recording labels/predictions must be finite binary values.');
end
uRec = unique(recordId,'stable');
if numel(uRec) ~= numel(yRec)
    error('mwl:subjectMetrics:recordings','One true/predicted label is required per recording.');
end
recordSubject = nan(numel(uRec),1);
recordCorrect = false(numel(uRec),1);
for i = 1:numel(uRec)
    ids = unique(subject(recordId == uRec(i)));
    if numel(ids) ~= 1
        error('mwl:subjectMetrics:group','Every recording must map to exactly one subject.');
    end
    recordSubject(i) = ids;
    recordCorrect(i) = yRec(i) == yhRec(i);
end
subjectIds = unique(recordSubject,'stable');
subjectAccuracy = nan(numel(subjectIds),1);
for i = 1:numel(subjectIds)
    subjectAccuracy(i) = mean(recordCorrect(recordSubject == subjectIds(i)));
end
end
