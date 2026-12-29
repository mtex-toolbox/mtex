function sVF = grad(sF, varargin)
% calculates the gradient of a spherical harmonic
%
% Syntax
%   sVF = grad(sF) % returns the gradient as a spherical vector field 
%   g = grad(sF, v) % return the gradient in point v as vector3d
%
% Input
%  sF - @S2FunHarmonic
%  v - @vector3d
%
% Output
%  sVF - @sphericalVectorFieldHarmonic
%    g - @vector3d
%

if check_option(varargin,'lazy')
  sVF = S2VectorFieldHandle(@(v) localGrad([sF.drho; sF.dthetasin],v));
  return
end

% fallback to generic method
if check_option(varargin,'check')
  sVF = grad@S2Fun(sF,varargin{:});
  return
end

if nargin>1 && isa(varargin{1},'vector3d') && isempty(varargin{1})
  sVF = vector3d; 
  return
end

% if bandwidth is zero there is nothing to do
if sF.bandwidth == 0 
  if nargin>1
    sVF = vector3d.zeros(size(varargin{1}));
  else
    sVF = S2FunHarmonic(0);
  end
  return; 
end

if check_option(varargin,'old')
  sVF = S2VectorFieldHarmonic.quadrature(@(v) localGrad([sF.drho; sF.dthetasin],v),'bandwidth',sF.bandwidth);
  return
end

% Use Varshalovich 5.8.3(a) equation (10)&(11), which take the coefficient of
% degree n and order k to the degrees n+1 and n-1 and the orders k+1, k-1, k
N = sF.bandwidth;
n = repelem(0:N,2*(0:N)+1).';
k = (1:(N+1)^2).' - (n.^2+n+1);
f = sF.fhat(:);
fhat = zeros((N+2)^2,3);
s = 1-2*(k>=0); t = 1-2*(k<=0);
A = f .* n .* [s/2.*sqrt((n+k+1).*(n+k+2)), t/2.*sqrt((n-k+1).*(n-k+2)), -sqrt((n+1).^2-k.^2)] ./ sqrt((2*n+1).*(2*n+3));
B = f .* (n+1) .* [s/2.*sqrt(max(0,(n-k-1).*(n-k))), t/2.*sqrt(max(0,(n+k-1).*(n+k))), sqrt(n.^2-k.^2)] ./ sqrt(max(1,(2*n-1).*(2*n+1)));
dk = [1 -1 0];
for i = 1:3
  fhat((n+1).^2+n+2+k+dk(i),i) = A(:,i);
  ind = abs(k+dk(i)) < n;
  j = (n(ind)-1).^2+n(ind)+k(ind)+dk(i);
  fhat(j,i) = fhat(j,i) + B(ind,i);
end

%change basis of the gradient to canonical basis
A = fhat;
fhat(:,1) = A(:,1)+A(:,2);
fhat(:,2) = 1i*(A(:,2)-A(:,1));

sVF = S2VectorFieldHarmonic( S2FunHarmonic(fhat) );

if nargin > 1 && isa(varargin{1},'vector3d')
  v = varargin{1};
  sVF = vector3d(sVF.eval(v));
end

end


function g = localGrad(sF,v)

gg = real(sF.eval(v));
[th,rh] = polar(v);

sinTh = max(1e-7,sin(th));

x = gg(:,2) .* cos(rh) .* cos(th) - gg(:,1) .* sin(rh);
y = gg(:,2) .* sin(rh) .* cos(th) + gg(:,1) .* cos(rh);
z = -gg(:,2) .* sin(th);

g = vector3d(x,y,z) ./ sinTh;

%sVF = ...
%  y(:, 1) ./ sin(v.theta) .* S2VectorField.rho(v)+ ...
%  y(:, 2) ./ sin(v.theta) .* S2VectorField.theta(v);

%g(isnan(g)) = vector3d([0 0 0]);

end
