function f = evalEquispacedFFT(SO3F,rot,varargin)
% Evaluate an @SO3FunHarmonic on an equispaced grid in Euler angles
%     $$(\alpha_a,\beta_b,\gamma_c) = (\frac{2\pi a}{H_1},\frac{\pi b}{H_2-1},\frac{2\pi c}{H_3})$$
% where $a=0,...,H_1-1$, $b=0,...,H_2-1$ and $c=0,...,H_3-1$.
%
% Therefore we sum the harmonic series over the degrees on every ring of
% constant beta and use equispaced FFTs in the other two angles.
%
% Syntax
%   f = evalEquispacedFFT(SO3F,rot)
%
% Input
%  SO3F - @SO3FunHarmonic
%  rot - @quadratureSO3Grid - 'ClenshawCurtis'
%
% Output
%  f - values at this grid points
%  nodes - @orientation
%
% Example
%   % construct quadrature grid and evaluate there. Output will be a unique
%   % part of this grid
%   SO3F = SO3FunHarmonic.example;
%   rot = quadratureSO3Grid(62,SO3F.CS)
%   v = evalEquispacedFFT(SO3F,rot);
%
%   % for big grid sizes the construction of the quadrature grid is memory
%   % expansive. Hence construct struct, but the output is full sized
%   rot = struct('scheme','ClenshawCurtis','bandwidth',350,'CS',SO3F.CS,'SS',specimenSymmetry)
%   v = evalEquispacedFFT(SO3F,rot);
%
% See also
% SO3FunHarmonic/eval SO3FunHarmonic/evalNFSOFT SO3FunHarmonic.SO3FunHarmonic

% TODO: Extend to general equispaced grids and usage by plotting allows to
% plot SO3FunHarmonics of high bandwidth

if ~strcmp(rot.scheme,'ClenshawCurtis')
  error(['Evaluation of SO3FunHarmonics by an equispaced FFT is only implemented ' ...
         'for quadratureSO3Grid with ClenshawCurtis scheme.'])
end

% if isa(rot,'orientation')
%   ensureCompatibleSymmetries(SO3VF,rot)
% end

N = SO3F.bandwidth;
rZ = [SO3F.SRight.multiplicityZ,SO3F.SLeft.multiplicityZ];

% the grid has 2*rot.bandwidth+1 rings beta and covers only the fundamental
% region of the Z-axis symmetries in the first and third Euler angle
H = (2*rot.bandwidth+2)./rZ;

% the function is f = F_0 + 2 Re sum_k F_k exp(i k gamma) with
% F_k = sum_l F_kl(beta) exp(i l alpha), k and l multiples of the symmetries
fhat = double(reshape(SO3F.fhat,size(SO3F.fhat,1),[]));
if N <= rot.bandwidth
  F = ifft(wignerTrafomex(N,fhat,rZ,[2*rot.bandwidth,H(2)]),[],3);
  f = prod(H)*ifft(F,H(1),1,'symmetric');
else % orders that coincide on the grid are summed
  L = floor(N/rZ(2));
  F = wignerTrafomex(N,fhat,rZ,[2*rot.bandwidth,2*L+1]);
  F(1,:,:,:) = F(1,:,:,:)/2;
  f = zeros(H(1),2*rot.bandwidth+1,H(2),size(F,4));
  for j = 1:size(F,4)
    f(:,:,:,j) = 2*prod(H)*real(ifft(ifft(circFold(F(:,:,[L+2:end,1:L+1],j),[0 0 -L],[H(1) size(F,2) H(2)]),[],1),[],3));
  end
end

% real and imaginary part of complex valued functions
if size(f,4) > numel(SO3F), f = complex(f(:,:,:,1:end/2),f(:,:,:,end/2+1:end)); end

% output is only the unique part of f
if isa(rot,'quadratureSO3Grid')
  f = reshape(f,[],numel(SO3F));
  f = f(rot.ifullGrid,:);
end
if ~isscalar(SO3F), f = reshape(f,[numel(f)/numel(SO3F) size(SO3F)]); end

end
