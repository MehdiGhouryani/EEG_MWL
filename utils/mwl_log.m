function mwl_log(level, fmt, varargin)
% Structured logger. mwl_log('INIT', stepName) opens a new log file.
% mwl_log(level, fmt, ...) writes: time | LEVEL | step | message.
persistent logFile stepName
if isempty(stepName)
    stepName = 'main';
end
level = upper(level);
if strcmp(level, 'INIT')
    cfg = mwl_config();
    if ~isfolder(cfg.logDir)
        mkdir(cfg.logDir);
    end
    stepName = fmt;
    logFile  = fullfile(cfg.logDir, ...
        sprintf('%s_%s.log', stepName, datestr(now, 'yyyymmdd_HHMMSS')));
    level    = 'INFO';
    fmt      = 'log file: %s | config: tag=%s useASR=%d eyeThresh=%.2f seed=%d matlab=%s';
    varargin = {logFile, cfg.tag, cfg.useASR, cfg.eyeThresh, cfg.seed, version('-release')};
end
msg  = regexprep(sprintf(fmt, varargin{:}), '\s*\n\s*', ' ');
line = sprintf('%s | %-5s | %-6s | %s', ...
    datestr(now, 'yyyy-mm-dd HH:MM:SS'), level, stepName, msg);
fprintf('%s\n', line);
if ~isempty(logFile)
    fid = fopen(logFile, 'a');
    if fid > 0
        fprintf(fid, '%s\n', line);
        fclose(fid);
    end
end
end
