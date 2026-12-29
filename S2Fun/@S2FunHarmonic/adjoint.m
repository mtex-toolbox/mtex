function sF = adjoint(v,y, varargin)
% Compute the adjoint S2-Fourier transform of given evaluations on a 
% specific quadrature grid.
% 
% This method sums over the nodes, by FFTs along the rings of an equispaced
% grid or by an adjoint NFFT for high bandwidth and many nodes. It does not
% use the NFSFT as the older method |S2FunHarmonic.adjointNFSFT| does.
%
% Syntax
%   sF = S2FunHarmonic.adjoint(vec,values)
%   sF = S2FunHarmonic.adjoint(vec,values,'bandwidth',32,'weights',w)
%
% Input
%  vec    - @vector3d, @quadratureS2Grid,
%  values - double
%
% Output
%  sF - @S2FunHarmonic
%
% Options
%  bandwidth - maximal harmonic degree (default: getMTEXpref('defaultS2Bandwidth'))
%  weights   - quadrature weights
%
% Flags
%  'nfsft'             - use (mostly slower) NFSFT algorithm
%  'directComputation' - direct evaluation of Fourier sums (no nfft)
%
% See also
% S2FunHarmonic/quadrature S2FunHarmonic/adjointNFSFT 
% S2FunHarmonic/approximate S2FunHarmonic/interpolate


% Use NFSFT of nfft toolbox
if check_option(varargin,'nfsft')
  sF = S2FunHarmonic.adjointNFSFT(v,y,varargin{:});
  return
end

persistent keepPlanNFFT;

% kill plan
if check_option(varargin,'killPlan') 
  if isempty(keepPlanNFFT), return, end
  nfftmex('finalize',keepPlanNFFT);
  keepPlanNFFT = [];
  sF=[];
  return
end

% the frame of the result: an explicit frame wins, then an explicit convention,
% then the frame of the nodes
fr = getClass(varargin,'referenceFrame');
if isempty(fr)
  pC = getClass(varargin,'plottingConvention');
  if ~isempty(pC)
    fr = specimenSymmetry.frameFor(pC);
  else
    fr = getFrame(v);
  end
end
applyFrame = isempty(getClass(varargin,'symmetry')) && ~isempty(fr);

% multivariate case
y = reshape(y,length(v),[]);
len = size(y,2);
sz = size(y);


% -------------- (1) get weights and values for quadrature ----------------

if v.antipodal 
  v.antipodal = 0; 
  varargin{end+1} = 'antipodal'; 
end

if isa(v,'quadratureS2Grid')
  N = v.bandwidth;
  W = v.weights;
else
  N = get_option(varargin,'bandwidth', getMTEXpref('defaultS2Bandwidth'));
  v = v(:);  
  W = get_option(varargin,'weights',1);
end


% check for Inf-values (quadrature fails)
if any(isinf(y(:)))
  ind = isinf(y);
  m = max( abs(y(~ind)) ,[],'all')*1e+10;
  y(ind) = sign(y(ind)) .* m;
  warning(['There are poles at some quadrature nodes. They are set to +-',num2str(m,3),'.'])
  % error('There are poles at some quadrature nodes.')
end
if any(isnan(y(:)))
  warning('There are Nan values in some nodes. They are set to 0.')
  y(isnan(y)) = 0;
end

if isempty(v)
  sF = S2FunHarmonic(0);
  if applyFrame, sF = setFrame(sF,fr); end
  return
end
% real and imaginary part of complex values
y = double(W(:).*y);
if ~isreal(y) && ~isalmostreal(y,'precision',10,'norm',1), y = [real(y),imag(y)]; else, y = real(y); end

% -------------------- (2) Adjoint spherical transform --------------------

if isa(v,'quadratureS2Grid') && isEquispaced(v)

  % the FFT along the rings of the grid, then the sum over the rings
  fhat = sphericalHarmonicTrafoAdjointmex(N,fft(reshape(y,size(v.x,1),size(v.x,2),[]),[],2));

elseif check_option(varargin,'directComputation') || sumAtNodes(length(v),N,'adjoint')

  % sum over the nodes
  if check_option(varargin,'createPlan'), sF = []; return; end
  fhat = sphericalHarmonicTrafoAdjointmex(N,y,double(v.x),double(v.y),double(v.z));

elseif ~ismac && ~ispc

  % spread the nodes onto a lattice, FFTs, then the sum over the rings
  if check_option(varargin,'createPlan'), sF = []; return; end
  F = permute(spreadNodes([N+1,2*N+2],12,y,double(v.x),double(v.y),double(v.z)),[2 1 4 3]);
  fhat = sumRings(N,F([N+2:end,1:N+1],:,:));

else

  % set vector3d as nodes in plan, a non finite one as 0 with value 0
  [tr,isBadNode,shift] = nfftNodesmex(double(v.x),double(v.y),double(v.z),-ceil(N/2));
  y(isBadNode,:) = 0;

  % the lattice of a real valued function, orders k2 >= 0 (-1 for even N)
  N1 = 2*N+2;
  N2 = N+1+mod(N+1,2);

  if check_option(varargin,'keepPlan')
    plan = keepPlanNFFT;
  else
    % {FFTW_ESTIMATE} or 64 - plan by a heuristic instead of measurements
    fftw_flags = int8(64);
    nfft_flags = 1+2^12+2^10+2^13; % PRE_PHI_HUT | NFFT_OMP_BLOCKWISE_ADJOINT | FFTW_INIT | NFFT_PRUNED_FFT
    % nfft cutoff and oversampling, the pair S2FunHarmonic/eval uses
    m = get_option(varargin,'cutoffParameter',6);
    sigma = get_option(varargin,'oversampling',2);
    plan = nfftmex('init_guru',{2,N1,N2,length(v),fftLength(sigma*N1),fftLength(sigma*N2),m,nfft_flags,fftw_flags});
    nfftmex('set_x',plan,tr);
    nfftmex('precompute_psi',plan);
  end

  if check_option(varargin,'createPlan')
    keepPlanNFFT = plan;
    sF=[];
    return
  end

  % the adjoint of the steps of S2FunHarmonic/eval
  F = zeros(N1,N+1,size(y,2));
  for k = 1:size(y,2)
    nfftmex('set_f',plan,y(:,k).*conj(shift));
    nfftmex('adjoint',plan);
    h = reshape(nfftmex('get_f_hat',plan),N2,N1);
    F(:,:,k) = h(N2-N:end,[N+2:end,1:N+1]).';
  end
  fhat = sumRings(N,F);

  % keep or kill plan
  if check_option(varargin,'keepPlan')
    keepPlanNFFT = plan;
  else
    nfftmex('finalize',plan);
  end

end

if size(fhat,2) > len, fhat = fhat(:,1:end/2) + 1i*fhat(:,end/2+1:end); end

% ------------------- (3) Construct S2FunHarmonic ------------------------

sF = S2FunHarmonic(fhat,varargin{:});
sF = reshape(sF,sz(2:end));
if applyFrame, sF = setFrame(sF,fr); end

end

function fhat = sumRings(N,F)
% FFT from the frequencies [0:N,-N-1:-1] in theta to the rings, then the sum over them

N1 = 2*N+2;
F = conj(fft(F,[],1))/N1;
F(2:N+1,:,:) = F(2:N+1,:,:) + (-1).^(0:N).*F(N1:-1:N+3,:,:);
fhat = sphericalHarmonicTrafoAdjointmex(N,F(1:N+2,:,:));

end
