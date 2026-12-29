function h = plot(obj,varargin)
% two dimensional plot of an embedding
%
% Syntax
%   plot(e)
%
%   h = plot(e)
%
% Input
%  e - @embedding
%
% Output
%  h - graphics handle

d = double(obj);

% principal component scores, each axis signed as pca does
[~,~,V] = svd(d - mean(d),'econ');
[~,m] = max(abs(V),[],1);
d = (d - mean(d)) * (V .* sign(V(sub2ind(size(V),m,1:size(V,2)))));

h = scatter(d(:,1),d(:,2),varargin{:});

if nargout == 0, clear h; end



