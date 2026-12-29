function [i,j] = pointSearch(X,Y,k,varargin)
% nearest rows of X to the rows of Y
%
% Syntax
%   [ind,d] = pointSearch(X,Y,k)       % the k nearest rows of X and their distances, one row per row of Y
%   [i,j] = pointSearch(X,Y,r,'range') % all pairs with norm(Y(i,:) - X(j,:)) <= r
%   S = pointSearch(X)                 % a searcher of X, for many searches in the same X
%
% Input
%  X - n x d double, or a searcher of it
%  Y - m x d double
%
% Description
% Uses knnsearch and rangesearch of the Statistics and Machine Learning
% Toolbox when it is available. Otherwise the nearest neighbour in 2d and 3d
% comes from a Delaunay triangulation and everything else from a blockwise
% brute force search.

persistent hasStats
if isempty(hasStats)
  hasStats = license('test','Statistics_Toolbox') && exist('knnsearch','file') > 0;
end

% a KD tree, or the points themselves in the field X a KD tree also has
if nargin == 1
  if hasStats, i = createns(X); else, i = struct('X',X); end
  return
end
isRange = check_option(varargin,'range');

if isobject(X) || (hasStats && ~isstruct(X))
  if ~isRange, [i,j] = knnsearch(X,Y,'K',k); return; end
  ind = rangesearch(X,Y,k);
  i = repelem(1:numel(ind),cellfun('prodofsize',ind)).';
  j = [zeros(1,0) ind{:}].';
  return
end
if isstruct(X), X = X.X; end

% the triangulation merges duplicates and is empty for degenerate points
if ~isRange && k == 1 && any(size(X,2) == [2 3])
  [Xu,ia] = unique(X,'rows');
  dt = delaunayTriangulation(Xu);
  if ~isempty(dt.ConnectivityList)
    [i,j] = nearestNeighbor(dt,Y); i = ia(i);
    return
  end
end

% squared distances less |Y|^2, in blocks of rows of Y
nX = sum(X.^2,2);
bs = max(1,floor(1e7/size(X,1)));
i = cell(ceil(size(Y,1)/bs),1); j = i;
for b = 1:numel(i)
  id = (b-1)*bs+1 : min(b*bs,size(Y,1));
  D = nX - 2*X*Y(id,:).';
  nY = sum(Y(id,:).^2,2).';
  if isRange
    [j{b},i{b}] = find(D <= k^2 - nY);
    i{b} = i{b} + id(1) - 1;
  else
    [D,ib] = mink(D,k,1);
    i{b} = ib.'; j{b} = sqrt(max(D + nY,0)).';
  end
end
i = vertcat(i{:}); j = vertcat(j{:});

end
