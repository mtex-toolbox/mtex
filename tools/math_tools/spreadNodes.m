function F = spreadNodes(sz,w,v,varargin)
% Fourier sums over many rotations or directions by one pass over them
%
% Description
% Spreads the values by a Kaiser Bessel window of w points in every angle onto
% a lattice of twice the size and divides the window out behind the FFT. In
% contrast to an nfft nothing is stored per node. The relative error is about
% 1e-7 for w = 6 and 1e-12 for w = 12.
%
% Syntax
%   F = spreadNodes([K,J,H],w,v,a,b,c,d,r) % rotations
%   F = spreadNodes([K,J],w,v,x,y,z)       % directions
%
% Input
%  K, J, H - number of frequencies in the angles gamma, beta, alpha or rho, theta
%  w - even number of window points
%  v - real values, a column per function
%  a, b, c, d - quaternion components
%  r - multiplicities [right,left] of the Z-axis symmetries, factors of gamma, alpha
%  x, y, z - components of the directions
%
% Output
%  F - sum of v*exp(i*(k*r(1)*gamma + j*beta + l*r(2)*alpha)) for k = 0:K-1,
%      j = -J/2:J/2-1 and l = -H/2:H/2-1, the functions in the last dimension
%
% See also
% SO3FunHarmonic/adjoint S2FunHarmonic/adjoint fftLength

n = fftLength(max([4*sz(1),2*sz(2:end)],2*w+2));

% the window as a polynomial between each two of its points
be = pi*sqrt(0.5625*w^2-0.8);
D = w+4;
x = cos(pi*(0.5:2*D)/(2*D)).';
C = x.^(D-1:-1:0) \ besseli(0,be*sqrt(1-((x+1+2*(0:w-1))/w-1).^2));

F = spreadNodesmex(n,C,v,varargin{:});

% the lattice is real and starts at the angles -pi*(n+w)/n, but -pi*w/n in beta
for d = [1,numel(sz):-1:2]
  if d == 1, k = 0:sz(1)-1; else, k = -sz(d)/2:sz(d)/2-1; end
  s = (w + (d~=2)*n(d))/2;
  y = sqrt(be^2-(pi*w*k/n(d)).^2);
  id = {':',':',':',':'}; id{d} = mod(k,n(d))+1;
  F = fft(F,n(d),d);
  F = F(id{:}) .* reshape(exp(2i*pi*s*k/n(d)).*y./(w*sinh(y)),[ones(1,d-1),numel(k),1]);
end
F = conj(F);

end
