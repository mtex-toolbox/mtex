% the harmonic transforms with the binaries of this platform: direct sums against
% the nfft and against one pass over the nodes, their times, and "clear mex"
%
% Driven by .github/workflows/build-mex.yml. Run from the repository root.

addpath(pwd);
startup_mtex;
rng(0); cs = crystalSymmetry('m-3m');
SO3F = SO3FunHarmonic(randn(deg2dim(33),1),cs); SO3F.isReal = 1;
S2F = S2FunHarmonic(randn(65^2,1)); S2F.isReal = 1;

fprintf('\n%s, times in ms\n',mexext);
for M = [1e3 1e4 1e5 1e6]
  o = orientation.rand(M,cs); v = vector3d.rand(M); w = randn(M,1);
  compare('SO(3) eval',M,@(varargin) SO3F.eval(o,varargin{:}),'direct');
  compare('S2 eval',M,@(varargin) S2F.eval(v,varargin{:}),'direct');
  compare('SO(3) adjoint',M,@(varargin) SO3FunHarmonic.adjoint(o,w,'bandwidth',32,varargin{:}).fhat,'directComputation');
  compare('S2 adjoint',M,@(varargin) S2FunHarmonic.adjoint(v,w,'bandwidth',64,varargin{:}).fhat,'directComputation');
end

% the waiting threads must not lose their code
clear mex %#ok<CLMEX>
pause(1);
compare('after clear mex',M,@(varargin) S2F.eval(v,varargin{:}),'direct');

function compare(name,M,f,flag)
f(); tic; a = f(); t = toc;
f(flag); c = cputime; tic; b = f(flag); s = toc; c = (cputime-c)/s;
e = max(abs(a(:)-b(:)))/max(abs(b(:)));
fprintf('%-16s %8d nodes: %8.2f, sum %8.2f on %4.1f threads, difference %.0e\n',name,M,t*1e3,s*1e3,c,e);
assert(e < 1e-6,'%s: the transforms differ by %.0e',name,e);
end
