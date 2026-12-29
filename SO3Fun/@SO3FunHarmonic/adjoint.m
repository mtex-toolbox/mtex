function SO3F = adjoint(rot,values, varargin)
% Compute the adjoint SO(3)-Fourier/Wigner transform of given evaluations 
% on specific nodes.
%
% This method sums over the nodes, by FFTs in two Euler angles on an equispaced
% grid or by an adjoint NFFT for high bandwidth and many nodes. It does not use
% the NFSOFT as the older method |SO3FunHarmonic.adjointNFSOFT| does.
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
%  'gridded'           - round the rotations onto a regular Clenshaw Curtis
%                        quadrature grid and use the plain FFT instead of
%                        the NFFT (fast approximation for many rotations)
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

% ------ approximate adjoint by rounding onto a regular grid + FFT --------
% For many rotations it is much cheaper to round them onto the nearest
% nodes of a regular Clenshaw Curtis quadrature grid, accumulate their
% values there and compute the adjoint transform by the plain FFT below
% instead of the NFFT. The rounding error is at most half the grid spacing,
% i.e. pi/(2N) in the second Euler angle.
if check_option(varargin,'gridded') && ~isa(rot,'quadratureSO3Grid')

  N = get_option(varargin,'bandwidth', getMTEXpref('defaultSO3Bandwidth'));

  % quadrature weights are just factors of the values
  W = get_option(varargin,'weights',1);
  values = W(:) .* values;

  % Use a grid with trivial symmetries: the point measure given by the
  % rotations has no grid symmetry to exploit (the symmetrisation of the
  % result remains the task of the caller, as for the NFFT branch below).
  % The grid is oversampled to reduce the rounding error - the transform
  % is computed at bandwidth NG and truncated to N afterwards (by the
  % 'bandwidth' option in the constructor). The cap bounds the memory
  % of the FFT over the full Euler angle tensor.
  NG = min(2*N, max(N,128));
  SO3G = quadratureSO3Grid(NG,'ClenshawCurtis',crystalSymmetry,specimenSymmetry);

  % accumulate the values at the nearest grid nodes - a non finite node has
  % no nearest node, but its value is zero, so any index will do
  if any(isBadNode)
    id = ones(length(rot),1);
    id(~isBadNode) = find(SO3G,rot(~isBadNode));
  else
    id = find(SO3G,rot(:));
    id = id(:);
  end
  v = zeros(length(SO3G),len);
  for k = 1:len
    v(:,k) = accumarray(id,values(:,k),[length(SO3G) 1]);
  end

  % the FFT based adjoint multiplies by the quadrature weights of all
  % duplicated full-grid entries - compensate for this so that exactly the
  % accumulated point masses enter the transform
  sumW = accumarray(SO3G.iuniqueGrid(:),SO3G.weights(:),[length(SO3G) 1]);
  v = v ./ sumW;

  % antipodal has to wait until the true symmetries are restored - on the
  % trivial symmetry grid result it would fail (CS and SS do not coincide)
  isAntipodal = check_option(varargin,'antipodal');
  varargin = delete_option(varargin,'antipodal');
  varargin = delete_option(varargin,'weights',1);
  varargin = delete_option(varargin,'gridded');
  SO3F = SO3FunHarmonic.adjoint(SO3G,v,varargin{:});

  % restore the symmetries of the input rotations and project onto the
  % symmetric subspace, as the constructor does below
  SO3F.CS = SRight; SO3F.SS = SLeft;
  SO3F = symmetrise(SO3F);
  SO3F.antipodal = isAntipodal;
  SO3F = reshape(SO3F,sz(2:end));
  return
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

if isCC

  % The grid covers only the fundamental region of the Z-axis symmetries in the
  % first and third Euler angle, so FFTs of its length give the multiples of the
  % symmetries, then the sum over the rings beta
  n = size(rot.iuniqueGrid,1:3);
  F = fft(reshape(values,n(1),n(2),n(3),[]),[],1);
  fhat = wignerTrafoAdjointmex(N,fft(F(1:floor(N/rZ(1))+1,:,:,:),[],3),rZ);

elseif check_option(varargin,'directComputation') || sumAtNodes(length(rot),N,rZ)

  % sum over the nodes
  fhat = wignerTrafoAdjointmex(N,values,rZ,double(rot.a),double(rot.b),double(rot.c),double(rot.d));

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