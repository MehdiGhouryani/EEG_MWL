function out = mwl_quiet(fh, varargin)
% Run fh(varargin{:}) without console output; returns the first output.
[~] = evalc('out = fh(varargin{:});');
end
