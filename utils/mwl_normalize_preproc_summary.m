function M = mwl_normalize_preproc_summary(M,sourceName)
% Normalize preprocessing summary schema across current and legacy runs.
% Older summaries used "Cond"; current summaries use "Condition".
if nargin < 2 || isempty(sourceName)
    sourceName = 'preprocessing summary';
end
if ~istable(M)
    error('mwl:summary:type','%s must be a MATLAB table.',sourceName);
end

names = M.Properties.VariableNames;
hasCondition = ismember('Condition',names);
hasCond = ismember('Cond',names);
if hasCondition && hasCond
    if any(string(M.Condition) ~= string(M.Cond))
        error('mwl:summary:ambiguousCondition', ...
            '%s contains conflicting Cond and Condition columns.',sourceName);
    end
elseif ~hasCondition && hasCond
    M.Properties.VariableNames{strcmp(names,'Cond')} = 'Condition';
elseif ~hasCondition
    error('mwl:summary:missingCondition', ...
        '%s must contain a Condition column (legacy name: Cond).',sourceName);
end

required = {'Subject','Condition','Label','FileName'};
for k = 1:numel(required)
    if ~ismember(required{k},M.Properties.VariableNames)
        error('mwl:summary:missingColumn', ...
            '%s is missing required column "%s".',sourceName,required{k});
    end
end
end
