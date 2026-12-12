function harness_run_v6()
% Runs step10_ic_profiles and step11_blinkfree (each in its own try/catch), then writes the
% summary with harness_summarize_v6. A full run takes about one hour; when the outputs exist,
% call harness_summarize_v6 alone.
setup_project(false);
mwl_log('INIT', 'harness_v6');
steps = {@step10_ic_profiles, @step11_blinkfree};
names = {'step10', 'step11'};
for k = 1:numel(steps)
    t0 = tic;
    try
        steps{k}();
        status = sprintf('OK (%.1f min)', toc(t0) / 60);
    catch ME
        status = sprintf('FAILED [%s] %s', mwl_err_where(ME), ME.message);
    end
    mwl_log('INFO', '%s: %s', names{k}, status);
end
harness_summarize_v6();
end
