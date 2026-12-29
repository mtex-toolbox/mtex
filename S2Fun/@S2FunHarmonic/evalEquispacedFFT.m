function f = evalEquispacedFFT(sF,v,varargin)
% Evaluate an @S2FunHarmonic on an equispaced grid in spherical coordinates
%     $$(\theta_a,\rho_b) = (\frac{\pi a}{Htheta-1},\frac{2\pi b}{Hrho})$$
% where $a=0,...,Htheta-1$ and $b=0,...,Hrho-1$.
%
% Therefore we sum the harmonic series over the degrees on every ring of the
% grid and use an equispaced FFT along the rings.
%
% Syntax
%   f = evalEquispacedFFT(sF,v)
%
% Input
%  sF - @S2FunHarmonic
%  v - @quadratureS2Grid - 'ClenshawCurtis'
%
% Output
%  f - values at this grid points
%
% Example
%   % construct quadrature grid and evaluate there. Output will be a unique
%   % part of this grid
%   sF = S2FunHarmonic.smiley;
%   v = quadratureS2Grid(100,'ClenshawCurtis');
%   f = evalEquispacedFFT(sF,v);
%
%   % for big grid sizes the construction of the quadrature grid is memory
%   % expansive. Hence construct a struct, but the output is full sized
%   v = struct('scheme','ClenshawCurtis','bandwidth',1500)
%   f = evalEquispacedFFT(sF,v);
%
% See also
% S2FunHarmonic/eval S2FunHarmonic/evalNFSFT

if ~strcmp(v.scheme,'ClenshawCurtis')
  error(['Evaluation of S2FunHarmonics by an equispaced FFT is only implemented ' ...
         'for quadratureS2Grid with ClenshawCurtis scheme.'])
end

N = sF.bandwidth;
H = 2*v.bandwidth+2;

% the function is f = F_0 + 2 Re sum_k F_k(theta) exp(i k rho) with F on the
% rings theta = (0:2*v.bandwidth)*pi/(2*v.bandwidth) of the grid
F = sphericalHarmonicTrafomex(N,double(reshape(sF.fhat,size(sF.fhat,1),[])),2*v.bandwidth);
if N <= v.bandwidth
  f = H*ifft(F,H,2,'symmetric');
else % orders that coincide on the grid are summed
  F(:,1,:) = F(:,1,:)/2;
  f = 2*H*real(ifft(circFold(F,[0 0 0],[size(F,1) H size(F,3)]),[],2));
end

% real and imaginary part of complex valued functions
if size(f,3) > numel(sF), f = complex(f(:,:,1:end/2),f(:,:,end/2+1:end)); end
if ~isscalar(sF), f = reshape(f,[size(f,1)*H size(sF)]); end

end
