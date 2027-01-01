function f = eval(SO3F,rot,varargin)
% pointwise evaluation of SO3F at rotations rot
%
% sum_i \sum_j \sum_k  weights * psi(g*s_j h_i . s_k r_i)


% if isa(rot,'orientation')
%   ensureCompatibleSymmetries(SO3F,rot)
% end

s = size(rot);
rot = rotation(rot(:));

% one column for each symmetrically equivalent h
[h,l] = symmetrise(SO3F.h.normalize,'unique');
r = repelem(SO3F.r.normalize,l,1);
w = repelem(SO3F.weights./l,l,1);

% (rot × SS) × h
gh = (SO3F.SS.properGroup * rot).' * h;

f = SO3F.psi.eval(dot(gh,r.','noSymmetry')) * w;
f = reshape(mean(reshape(f,length(rot),[]),2),s);

if isalmostreal(f)
  f = real(f);
end
