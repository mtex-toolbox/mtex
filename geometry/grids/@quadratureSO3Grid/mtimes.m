function r = mtimes(a,b,varargin)
% a product with the nodes, plain orientations and no grid anymore

if isa(a,'quadratureSO3Grid'), a = orientation(a); end
if isa(b,'quadratureSO3Grid'), b = orientation(b); end
r = mtimes(a,b,varargin{:});

end
