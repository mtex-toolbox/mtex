function [u,inodes,iu] = uniqueQuadratureSO3Grid(N,scheme,varargin)
% Nearly disjoint list of orientations of an quadratureSO3Grid.
%
% The full grid covers one period of the rotations about Z of both
% symmetries. Nodes that are equivalent with respect to the 2-fold axes
% perpendicular to Z are identified.
%
% Syntax
%   [u,inodes,iu] = uniqueQuadratureSO3Grid(N,scheme,SRight,SLeft)
%
% Input
%  N - bandwidth
%  scheme - 'ClenshawCurtis' or 'GaussLegendre'
%  SRight, SLeft - @symmetry
%
% Output
%  u  - @orientation
%  inodes - index vector such that    u = nodes(inodes)
%  iu - index tensor (gamma x beta x alpha) such that    nodes = u(iu)
%
% See also
% orientation.unique SO3FunHarmonic.quadrature SO3FunHarmonic.SO3FunHarmonic

[SRight,SLeft] = extractSym(varargin);

% alpha and gamma are multiples of h
h = pi/(N+1);
if strcmp(scheme,'GaussLegendre')
  beta = acos(legendreNodesWeights(N+1,-1,1));
else
  beta = linspace(0,pi,2*N+1);
end

% linear index of the node with the zero based indices g, b, a
sz = [(2*N+2)/SRight.multiplicityZ, numel(beta), (2*N+2)/SLeft.multiplicityZ];
ind = @(g,b,a) 1 + mod(g,sz(1)) + sz(1)*(b + sz(2)*mod(a,sz(3)));
g = (0:sz(1)-1).'; b = 0:sz(2)-1; a = reshape(0:sz(3)-1,1,1,[]);
iu = ind(g,b,a);

% a 2-fold axis with polar angle rho maps (alpha,beta,gamma) from the right
% to (alpha+pi,pi-beta,-gamma-2*rho), use it if this is a node again
s = 2*rhoPerpZ(SRight)/h;
if abs(s-round(s)) < 1e-3
  iu = min(iu,ind(-g-round(s),flip(b),a+N+1));
end

% and from the left to (2*rho-alpha,pi-beta,gamma+pi)
s = 2*rhoPerpZ(SLeft)/h;
if abs(s-round(s)) < 1e-3
  iu = min(iu,reshape(iu(ind(g+N+1,flip(b),round(s)-a)),size(iu)));
end

% every class is represented by its first node
inodes = find(iu(:) == (1:numel(iu)).');
id(inodes) = 1:numel(inodes);
iu = reshape(id(iu),size(iu));

[g,b,a] = ind2sub(sz,inodes);
u = orientation.byEuler((a-1)*h,reshape(beta(b),[],1),(g-1)*h,'nfft',SRight,SLeft);

end
