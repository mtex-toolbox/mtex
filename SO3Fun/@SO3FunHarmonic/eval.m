function f = eval(SO3F,rot,varargin)
% point-wise evaluation 
%
% Description
% Evaluates the orientation dependent function $f$ on a given set of points by
% summing the series of Wigner-D functions at every point. For high bandwidth and
% many points the series is transformed into a trivariate Fourier series and
% evaluated by the NFFT.
%
% Syntax
%   f = eval(SO3F,rot)
%
% Input
%  SO3F - @SO3FunHarmonic
%  rot - @rotation (evaluation nodes)
%
% Output
%  f - double [numrot × size(SO3F)]
%
% Options
%  bandwidth - cut bandwidth of the harmonic series in evaluation process
%  cutoffParameter - NFFT window cutoff m (default: 6 for few nodes on a large lattice, 4 otherwise)
%  oversampling - NFFT oversampling factor sigma (default: 1.25 for few nodes on a large lattice, 2 otherwise)
%
% Flags
%  nfsoft - use Nonequispace Fast Fourier Transform of the NFFT3 Toolbox (expensive precomputations)
%  noNFFT - always sum the series
%
% See also
% SO3FunHarmonic/evalNFSOFT SO3FunHarmonic/evalEquispacedFFT SO3FunHarmonic.SO3FunHarmonic

if check_option(varargin,'nfsoft')
  f = evalNFSOFT(SO3F,rot,varargin{:});
  return
end

% if isa(rot,'orientation')
%   ensureCompatibleSymmetries(F,rot)
% end

% change evaluation method for quadratureSO3Grid
if isa(rot,'quadratureSO3Grid') && strcmp(rot.scheme,'ClenshawCurtis')
  f = evalEquispacedFFT(SO3F,rot,varargin{:});
  return
end

if isempty(rot), f = []; return; end

s = size(rot);
rot = rot(:);
M = length(rot);
N = min(SO3F.bandwidth,get_option(varargin,'bandwidth',inf));
fhat = double(reshape(SO3F.fhat,size(SO3F.fhat,1),[]));

% only the multiples of the rotational symmetries around the Z-axis are nonzero
rZ = [1,1];
if SO3F.SRight.id~=0 && SO3F.SLeft.id~=0
  rZ = [SO3F.SRight.multiplicityZ,SO3F.SLeft.multiplicityZ];
end

if check_option(varargin,{'noNFFT','direct'}) || sumAtNodes(M,N,rZ)

  % sum the series at every node
  f = wignerTrafomex(N,fhat,rZ,double(rot.a),double(rot.b),double(rot.c),double(rot.d));

else

  % the Fourier coefficients of the function in all Euler angles, orders k >= 0
  ghat = wignerTrafomex(N,fhat,rZ,[]);
  sz = size(ghat,1:3);

  % the nodes alpha, beta, gamma / (2 pi), alpha and gamma folded; a non finite
  % node makes nfft write outside its buffers and crash MATLAB, so it becomes 0
  % and its function value NaN afterwards; k starts at 0 instead of -sz(1)/2
  [abg,isBadNode,shift] = nfftNodesmex(double(rot.a),double(rot.b),double(rot.c),double(rot.d),rZ([2 1]),[0 -sz(1)/2]);

  % {FFTW_ESTIMATE} or 64 - plan by a heuristic instead of measurements
  fftw_flags = int8(64);
  nfft_flags = 1+2^12+2^10+2^13; % PRE_PHI_HUT | NFFT_OMP_BLOCKWISE_ADJOINT | FFTW_INIT | NFFT_PRUNED_FFT
  [m,sigma] = nfftParameters(M,sz,varargin{:});
  fftw_size = fftLength(sigma*sz);
  plan = nfftmex('init_guru',{3,sz(3),sz(2),sz(1),M,fftw_size(3),fftw_size(2),fftw_size(1),m,nfft_flags,fftw_flags});
  nfftmex('set_x',plan,abg);
  nfftmex('precompute_psi',plan);

  f = zeros(M,size(ghat,4));
  for j = 1:size(ghat,4)
    nfftmex('set_f_hat',plan,reshape(ghat(:,:,:,j),[],1));
    nfftmex('trafo',plan);
    f(:,j) = 2*real(shift .* nfftmex('get_f',plan));
  end
  f(isBadNode,:) = NaN;
  nfftmex('finalize',plan);

end

% real and imaginary part of complex valued functions
if size(f,2) > numel(SO3F), f = complex(f(:,1:end/2),f(:,end/2+1:end)); end
if isscalar(SO3F), f = reshape(f,s); else, f = reshape(f,[M size(SO3F)]); end

end
