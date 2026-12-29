function f = eval(sF,v,varargin)
% point-wise evaluation 
%
% Description
% Evaluates the spherical function $f$ on a given set of points by summing the
% series of spherical harmonics at every point. For high bandwidth and many
% points the series is transformed into a bivariate Fourier series and
% evaluated by the NFFT.
%
% Syntax
%   f = eval(sF,v)
%
% Input
%  sF - @S2FunHarmonic
%  v - @vector3d (evaluation nodes)
%
% Output
%  f - double [numrot × size(sF)]
%
% Options
%  bandwidth - cut bandwidth of the harmonic series in evaluation process
%  cutoffParameter - NFFT window cutoff m (default: 6)
%  oversampling - NFFT oversampling factor sigma (default: 2)
%
% Flags
%  nfsft - use Nonequispace Fast Fourier Transform of the NFFT3 Toolbox (expensive precomputations)
%  noNFFT - always sum the series
%
% See also
% S2FunHarmonic/evalNFSFT

if check_option(varargin,'nfsft')
  f = evalNFSFT(sF,v,varargin{:});
  return
end

% change evaluation method for quadratureS2Grid
if isa(v,'quadratureS2Grid') && isEquispaced(v)
  f = evalEquispacedFFT(sF,v,varargin{:});
  return
end

persistent keepPlanNFFT;

% kill plan
if check_option(varargin,'killPlan')
  if ~isempty(keepPlanNFFT), nfftmex('finalize',keepPlanNFFT); end
  keepPlanNFFT = [];
  f=[];
  return
end

if isempty(v), f = []; return; end

v = v(:);
M = length(v);
N = min(sF.bandwidth,get_option(varargin,'bandwidth',inf));
fhat = double(reshape(sF.fhat,size(sF.fhat,1),[]));

if check_option(varargin,{'noNFFT','direct'}) || sumAtNodes(M,N)

  % sum the series at every node
  if check_option(varargin,'createPlan'), f = []; return; end
  f = sphericalHarmonicTrafomex(N,fhat,double(v.x),double(v.y),double(v.z));

else

  % theta, rho / (2 pi); a non finite node makes nfft write outside its buffers
  % and crash MATLAB, so it becomes 0 and its function value NaN afterwards
  [tr,isBadNode,shift] = nfftNodesmex(double(v.x),double(v.y),double(v.z),-ceil(N/2));

  % the lattice of a real valued function, orders k2 >= 0 (-1 for even N)
  N1 = 2*N+2;
  N2 = N+1+mod(N+1,2);

  if check_option(varargin,'keepPlan')
    plan = keepPlanNFFT;
  else
    % {FFTW_ESTIMATE} or 64 - plan by a heuristic instead of measurements
    fftw_flags = int8(64);
    nfft_flags = 1+2^12+2^10+2^13; % PRE_PHI_HUT | NFFT_OMP_BLOCKWISE_ADJOINT | FFTW_INIT | NFFT_PRUNED_FFT
    m = get_option(varargin,'cutoffParameter',6);
    sigma = get_option(varargin,'oversampling',2);
    plan = nfftmex('init_guru',{2,N1,N2,M,fftLength(sigma*N1),fftLength(sigma*N2),m,nfft_flags,fftw_flags});
    nfftmex('set_x',plan,tr);
    nfftmex('precompute_psi',plan);
  end

  if check_option(varargin,'createPlan')
    keepPlanNFFT = plan;
    f=[];
    return
  end

  % the function is f = F_0 + 2 Re sum_k F_k(theta) exp(i k rho), where F_k is
  % even or odd in theta as k is and its Fourier coefficients come from N+2 rings
  F = sphericalHarmonicTrafomex(N,fhat,N+1);
  F(:,1,:) = F(:,1,:)/2;
  F = cat(1,F,(-1).^(0:N).*F(N+1:-1:2,:,:));
  F = conj(fft(F,[],1))/N1;

  f = zeros(M,size(F,3));
  for k = 1:size(F,3)
    ghat = [zeros(N1,N2-N-1),F([N+2:end,1:N+1],:,k)].';
    nfftmex('set_f_hat',plan,ghat(:));
    nfftmex('trafo',plan);
    f(:,k) = 2*real(shift .* nfftmex('get_f',plan));
  end
  f(isBadNode,:) = NaN;

  % keep or kill plan
  if check_option(varargin,'keepPlan')
    keepPlanNFFT = plan;
  else
    nfftmex('finalize',plan);
  end

end

% real and imaginary part of complex valued functions
if size(f,2) > numel(sF), f = complex(f(:,1:end/2),f(:,end/2+1:end)); end
f = reshape(f,[M size(sF)]);

end
