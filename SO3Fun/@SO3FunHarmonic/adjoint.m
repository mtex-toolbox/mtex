function SO3F = adjoint(rot,values, varargin)
% Compute the adjoint SO(3)-Fourier/Wigner transform of given evaluations 
% on specific nodes.
%
% This method sums over the nodes, by FFTs in two Euler angles on an equispaced
% grid or by an adjoint NFFT for high bandwidth and many nodes. For very many
% nodes the values are spread onto the lattice of the NFFT in one pass. It does
% not use the NFSOFT as the older method |SO3FunHarmonic.adjointNFSOFT| does.
%
% Syntax
%   SO3F = SO3FunHarmonic.adjoint(rot,values)
%   SO3F = SO3FunHarmonic.adjoint(rot,values,'bandwidth',32,'weights',w)
%
% Input
%  rot  - @quadratureSO3Grid, @rotation, @orientation, @SO3Grid
%  values - double
%
% Output
%  SO3F - @SO3FunHarmonic
%
% Options
%  bandwidth - maximal harmonic degree (default: getMTEXpref('defaultSO3Bandwidth'))
%  weights   - quadrature weights
%  cutOffParameter - NFFT window cutoff m (default: 6 for few nodes on a large lattice, 4 otherwise)
%  oversampling - NFFT oversampling factor sigma (default: 1.25 for few nodes on a large lattice, 2 otherwise)
%
% Flags
%  'nfsoft'            - use (mostly slower) NFSOFT algorithm
%  'directComputation' - direct evaluation of Fourier sums (no nfft)
%
% See also
% SO3FunHarmonic/quadrature SO3FunHarmonic/adjointNFSOFT
% SO3FunHarmonic/approximate SO3FunHarmonic/interpolate



% Use NFSOFT of nfft3 toolbox
if check_option(varargin,'nfsoft')
  SO3F = SO3FunHarmonic.adjointNFSOFT(rot,values,varargin{:});
  return
end

% -------------- (1) get weights and values for quadrature ----------------

sz = size(values);
len = prod(sz(2:end)); % vector valued case
values = reshape(values,[],len);

if isa(rot,'orientation')
  SRight = rot.CS; SLeft = rot.SS;
  if rot.antipodal, rot.antipodal = 0; varargin{end+1} = 'antipodal'; end
else
  [SRight,SLeft] = extractSym(varargin);
  rot = orientation(rot,SRight,SLeft);
end

% a non finite node makes nfft write outside its buffers and crash MATLAB - it
% cannot be removed from a plan, so zero its value and replace its coordinates
% below; a quadratureSO3Grid is finite by construction and is not tested
if isa(rot,'quadratureSO3Grid')
  isBadNode = false;
else
  isBadNode = ~(isfinite(rot.a) & isfinite(rot.b) & isfinite(rot.c) & isfinite(rot.d));
  isBadNode = isBadNode(:);
  if any(isBadNode)
    warning('There are non finite nodes. They are ignored.')
    values(isBadNode,:) = 0;
  end
end

if isa(rot,'quadratureSO3Grid')
  %  TODO: Multivariate quadratureSO3Grid
  N = rot.bandwidth;
  if strcmp(rot.scheme,'ClenshawCurtis')
    values = reshape(values(rot.iuniqueGrid,:),[size(rot.iuniqueGrid) size(values,2)]);
    W = rot.weights;
  else % use unique grid in NFFT in case of Gauss-Legendre quadrature
    if SRight.multiplicityPerpZ*SLeft.multiplicityPerpZ == 1
      GC = 1;
    else
      GC = groupcounts(rot.iuniqueGrid(:));
    end
    W = rot.weights(rot.ifullGrid).*GC;
  end
else
  N = get_option(varargin,'bandwidth', getMTEXpref('defaultSO3Bandwidth'));
  W = get_option(varargin,'weights',1);
end

% check for Inf-values (quadrature fails)
if any(isinf(values(:)))
  ind = isinf(values);
  m = max( abs(values(~ind)) ,[],'all')*1e+10;
  values(ind) = sign(values(ind)) .* m;
  warning(['There are poles at some quadrature nodes. They are set to +-',num2str(m,3),'.'])
  % error('There are poles at some quadrature nodes.')
end
if any(isnan(values(:)))
  warning('There are Nan values in some nodes. They are set to 0.')
  values(isnan(values)) = 0;
end

if isempty(rot)
  SO3F = SO3FunHarmonic(0,SRight,SLeft);
  return
end

% real and imaginary part of complex values
values = double(reshape(W,[],1) .* reshape(values,numel(values)/len,len));
if ~isreal(values) && ~isalmostreal(values,'precision',10,'norm',1)
  values = [real(values),imag(values)];
else
  values = real(values);
end

% ------------------ (2) Adjoint Wigner transform -------------------------

% only the multiples of the rotational symmetries around the Z-axis are needed
isCC = isa(rot,'quadratureSO3Grid') && strcmp(rot.scheme,'ClenshawCurtis');
rZ = [1,1];
if (SRight.id~=0 && SLeft.id~=0) || isCC, rZ = [SRight.multiplicityZ,SLeft.multiplicityZ]; end
[few,many] = sumAtNodes(length(rot),N,rZ);

if isCC

  % The grid covers only the fundamental region of the Z-axis symmetries in the
  % first and third Euler angle, so FFTs of its length give the multiples of the
  % symmetries, then the sum over the rings beta
  n = size(rot.iuniqueGrid,1:3);
  F = fft(reshape(values,n(1),n(2),n(3),[]),[],1);
  fhat = wignerTrafoAdjointmex(N,fft(F(1:floor(N/rZ(1))+1,:,:,:),[],3),rZ);

elseif check_option(varargin,'directComputation') || (few && ~many)

  % sum over the nodes
  fhat = wignerTrafoAdjointmex(N,values,rZ,double(rot.a),double(rot.b),double(rot.c),double(rot.d));

elseif many

  % spread the nodes onto a lattice, FFTs, then the sum over the degrees
  lat = [floor(N/rZ(1))+1, 2*N+2, 2*floor(N/rZ(2))+2];
  F = spreadNodes(lat,8,values,double(rot.a),double(rot.b),double(rot.c),double(rot.d),rZ);
  fhat = wignerTrafoAdjointmex(N,F,rZ,[]);

else

  % the adjoint of the steps of SO3FunHarmonic/eval
  K = floor(N/rZ(1))+1;
  lat = [K+mod(K,2), 2*N+2, 2*floor(N/rZ(2))+2];
  [abg,~,shift] = nfftNodesmex(double(rot.a),double(rot.b),double(rot.c),double(rot.d),rZ([2 1]),[0 -lat(1)/2]);

  % {FFTW_ESTIMATE} or 64 - plan by a heuristic instead of measurements
  fftw_flags = int8(64);
  nfft_flags = 1+2^12+2^10+2^13; % PRE_PHI_HUT | NFFT_OMP_BLOCKWISE_ADJOINT | FFTW_INIT | NFFT_PRUNED_FFT
  [m,sigma] = nfftParameters(length(rot),lat,varargin{:});
  fftw_size = fftLength(sigma*lat);
  plan = nfftmex('init_guru',{3,lat(3),lat(2),lat(1),length(rot),fftw_size(3),fftw_size(2),fftw_size(1),m,nfft_flags,fftw_flags});
  nfftmex('set_x',plan,abg);
  nfftmex('precompute_psi',plan);

  fhat = zeros(deg2dim(N+1),size(values,2));
  for j = 1:size(values,2)
    nfftmex('set_f',plan,values(:,j).*conj(shift));
    nfftmex('adjoint',plan);
    fhat(:,j) = wignerTrafoAdjointmex(N,reshape(nfftmex('get_f_hat',plan),lat),rZ,[]);
  end
  nfftmex('finalize',plan);

end

if size(fhat,2) > len, fhat = fhat(:,1:end/2) + 1i*fhat(:,end/2+1:end); end

% if the Z-axes make up the whole groups, the result is symmetric already
if numProper(SRight) == rZ(1) && numProper(SLeft) == rZ(2)
  varargin{end+1} = 'skipSymmetrise';
end

% ------------------- (3) Construct SO3FunHarmonic ------------------------

SO3F = SO3FunHarmonic(fhat,SRight,SLeft,varargin{:});
SO3F = reshape(SO3F,sz(2:end));

% if antipodal consider only even coefficients
SO3F.antipodal = check_option(varargin,'antipodal');

end