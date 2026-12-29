function sF = quadrature(f, varargin)
% Compute the S2-Fourier/harmonic coefficients of an given @S2Fun or
% given evaluations on a specific quadrature grid.
%
% Therefore we obtain the Fourier coefficients with numerical integration
% (quadrature), i.e. we choose a quadrature scheme of meaningful quadrature 
% nodes $v_m$ and quadrature weights $\omega_m$ and compute
%
% $$ \hat f_n^{k} = \int_{S^2} f(v)\, \overline{Y_n^{k}(v)} \mathrm{d}\my(v) \approx \sum_{m=1}^M \omega_m \, f(v_m) \, \overline{Y_n^{k}(v_m)}, $$
%
% for all $n=0,\dots,N$ and $k=-n,\dots,n$. 
%
% Therefore this method evaluates the given S2Fun on the quadrature grid.
% Afterwards it uses the adjoint NFSFT (nonequispaced fast spherical 
% Fourier transform) to quickly compute the above sums.
%
% Syntax
%   sF = S2FunHarmonic.quadrature(nodes,values,'weights',w)
%   sF = S2FunHarmonic.quadrature(f)
%   sF = S2FunHarmonic.quadrature(f, 'bandwidth', bandwidth)
%
% Input
%  values - double (first dimension has to be the evaluations)
%  nodes - @vector3d
%  f - function handle in vector3d (first dimension has to be the evaluations)
%
% Output
%  sF - @S2FunHarmonic
%
% Options
%  bandwidth - minimal degree of the spherical harmonic (default: getMTEXpref('defaultS2Bandwidth'))
%
% Flags
%  ClenshawCurtis - quadrature grid (default)
%  GaussLegendre  - quadrature grid
%  optimal        - precomputed quadrature design, see @quadratureS2Grid
%
% See also
% S2FunHarmonic/approximate S2FunHarmonic

% --------------------- (1) Input is (nodes,values) -----------------------

if isa(f,'vector3d')
  sF = S2FunHarmonic.adjoint(f,varargin{:});
  return
end

% ---------- (2) Get nodes, values and weights in case of S2Fun ----------

if isa(f,'function_handle')
  % only hand over a symmetry that was given, extractSym would fabricate one
  f = S2FunHandle(f,getClass(varargin,'symmetry'));
end

% commented out - seems to be obsolete and leads to misbehaviour for S2FunMLS
% if f.antipodal
  % f.antipodal = 0;
  % varargin{end+1} = 'antipodal';
% end

bw = get_option(varargin,'bandwidth', getMTEXpref('defaultS2Bandwidth'));

if check_option(varargin,'S2Grid')
  S2G = get_option(varargin,'S2Grid');
else
  % Clenshaw Curtis unless another scheme is asked for: the grid is exact up
  % to the bandwidth and its adjoint is a plain FFT
  if ~check_option(varargin,{'GaussLegendre','optimal','gauss'}), varargin{end+1} = 'ClenshawCurtis'; end
  S2G = quadratureS2Grid(max(bw,1),varargin{:});
end

% evaluate on S2Grid
values = f.eval(S2G);

% ----------------------- (3) Do adjoint NSOFT ----------------------------

% the function's own frame is only the fallback - a frame or convention
% passed by the caller comes first in the list and wins
sF = S2FunHarmonic.adjoint(S2G,values,varargin{:},f.frame);
sF.bandwidth = bw;

% if antipodal consider only even coefficients
if check_option(varargin,'antipodal') || S2G.antipodal 
  sF = sF.even;
end
