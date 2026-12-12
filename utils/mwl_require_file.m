function mwl_require_file(path, prevStep)
% Stop with a clear message if the output of a previous step is missing.
if ~isfile(path)
    error('mwl:missingInput', 'Missing file: %s. Run %s first.', path, prevStep);
end
end
