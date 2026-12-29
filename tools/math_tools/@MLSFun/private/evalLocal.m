function [vals,conds,info] = evalLocal(F,v,ind,weights,varargin)
% solve the local least squares problems and evaluate them at their centers
%
% Input
%  F       - @S2FunMLS, @SO3FunMLS
%  v       - centers
%  ind     - N × nn indices into F.nodes
%  weights - N × nn local weights, zero where ind is no neighbor
%
% Description
% The problems are solved in blocks that stay in the cache. Neighborhoods of
% similar size share a block, the columns behind its last positive weight
% drop out.

N = numel(v);
numf = numel(F);
dim = F.dim;
vals = zeros(N,numf);
conds = zeros(N,1);
if nargout > 2, info = initRegInfo(N); end

gridVals = reshape(F.values(:),numel(F.nodes),numf);
solveArgs = [solveOptions(F),varargin];

% in centered coordinates every center is the local origin
if F.centered, gBook = F.evalBasis(F.localOrigin).'; end

[last,order] = sort(max((weights > 0) .* (1:size(weights,2)),[],2));
blockSize = max(1,floor(2^25 / (32 * (last(N) + dim) * (dim + numf))));

for first = 1:blockSize:N
  I = order(first:min(first + blockSize - 1,N));
  M = numel(I);
  nn = max(last(first + M - 1),1);

  % the local systems are the pages of nn × ... × M books
  gridId = reshape(ind(I,1:nn).',[],1);
  centerId = repelem((1:M).',nn,1);
  G = localBasis(F,v.subSet(I),centerId,gridId);
  GBook = permute(reshape(G,nn,M,dim),[1 3 2]);
  WBook = reshape(weights(I,1:nn).',nn,1,M);
  fBook = permute(reshape(gridVals(gridId,:),nn,M,numf),[1 3 2]);
  if ~F.centered, gBook = permute(F.evalBasis(v.subSet(I)),[2 3 1]); end

  out = cell(1,max(nargout,1));
  [out{:}] = solve_lsq_book_constsize(WBook,GBook,fBook,'eval_vector',gBook,solveArgs{:});
  vals(I,:) = permute(sum(out{1} .* gBook,1),[3 2 1]);
  if nargout > 1, conds(I) = out{2}; end
  if nargout > 2, info = insertRegInfo(info,I,out{3}); end
end

if isalmostreal(F.values), vals = real(vals); end

end
