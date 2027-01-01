function ori = discreteSample(SO3F,npoints,varargin)
% evaluate an odf at orientation g
%

% take random polar angles: cos theta has the density psi on [-1,1]
M = 1000000;                   % discretisation parameter
t = linspace(-1,1,M);
c = cumsum(SO3F.psi.eval(t)); % cumulative distribution function
c = [0, c / c(end)];

[~,i] = histc(rand(npoints,1),c);
theta = acos(reshape(t(i),[],1));
  
% take random azimuthal angles
rho   = 2*pi*rand(npoints,1);

% take random position on the sphere
angle = 2*pi*rand(npoints,1);

% take random components
id = ones(npoints,1);
if numel(SO3F.weights) > 1
  id = discretesample(SO3F.weights / sum(SO3F.weights),npoints);
end
h = reshape(SO3F.h(id),[],1);
r = reshape(SO3F.r(id),[],1);

ori =  orientation(axis2quat(r,rho) .* axis2quat(orth(r),theta) ...
  .* axis2quat(r,angle) .* hr2quat(h,r), SO3F.CS, SO3F.SS);

% random symmetry elements
% (force a column, indexing the row vector SO3F.CS.rot would keep it a row)
ori = ori .* reshape(SO3F.CS.rot(randi(SO3F.CS.numSym,length(ori),1)),[],1);
if SO3F.SS.numSym>1
  ori = reshape(SO3F.SS.rot(randi(SO3F.SS.numSym,length(ori),1)),[],1) .* ori;
end