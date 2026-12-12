function out = mwl_quiet(fh, varargin)
% Run fh(varargin{:}) without console output; return first output.
[~] = evalc('out = fh(varargin{:});');
end
