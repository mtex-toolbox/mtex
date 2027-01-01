function S3G = equispacedSO3Grid(CS,SS,varargin)
% defines a equispaced grid in the orientation space
%
% Syntax
%   S3G = equispacedSO3Grid(CS,SS,'points',n)
%   S3G = equispacedSO3Grid(CS,'resolution',res)
%
%   % fill only a ball with radius of 20 degree
%   S3G = equispacedSO3Grid(CS,'maxAngle',20*degree)
%
% Input
%  CS  - @crystalSymmetry
%  SS  - @specimenSymmetry
%   n  - approximate number of points
%  res - resolution in radiant
%
% Output
%  S3G - @SO3Grid
%
% Options
%  maxAngle - radius of the ball to be filles
%  center - center of the ball
%
% See also
% equispacedS2Grid, SO3Grid/SO3Grid

% TODO: There is no option antipodal

% extract specimen symmetry if provided
if nargin == 1
  SS = specimenSymmetry.default;
elseif ~isa(SS,'symmetry')
  varargin = [{SS},varargin];
  SS = specimenSymmetry.default;
end

% may be we should populate only a ball
maxAngle = get_option(varargin,'maxAngle',2*pi);

persistent tmp

% the last grid is reused for the same frames, resolution, ball and center
center = get_option(varargin,'center',[]);
if ~isempty(tmp) && tmp.S3G.CS == CS && tmp.S3G.SS == SS && ...
    isappr(get_option(varargin,'resolution',5*degree),tmp.S3G.resolution) && ...
    isappr(maxAngle,tmp.maxAngle) && ...
    isempty(center) == isempty(tmp.center) && ...
    (isempty(center) || abs(dot(quaternion(center),quaternion(tmp.center))) > 1-1e-12) && ...
    ~check_option(varargin,'points') && ...
    tmp.S3G.antipodal == check_option(varargin,'antipodal')
  S3G = tmp.S3G;
  S3G.SS = SS;
  return
end

if maxAngle < pi/2/CS.multiplicityZ
  S3G = localOrientationGrid(CS,SS,maxAngle,varargin{:});
  return
end

% get fundamental region
[maxAlpha,maxBeta,maxGamma] = fundamentalRegionEuler(CS,SS,'SO3Grid',varargin{:},'equispacedSO3Grid');
maxGamma = maxGamma/2; % we will consider the interval -maxGamma/2 .. maxGamma/2

% 2-fold axes perpendicular to Z on both sides reflect alpha at the normal to the one in SS
minAlpha = 0;
if ~isempty(rhoPerpZ(CS)) && ~isempty(rhoPerpZ(SS))
  minAlpha = mod(rhoPerpZ(SS) - pi/2, pi/SS.multiplicityZ);
end

% determine resolution
if check_option(varargin,'points')

  points = get_option(varargin,'points');

  % the grid fills alpha, beta and gamma, but the resolution below is
  % calibrated on the two latter - a specimen symmetry narrows alpha
  points = points * 2*pi / maxAlpha;

  switch CS.LaueName  % special case: cubic symmetry
    case 'm-3'
      points = 3*points;
    case 'm-3m'
      points = 2*points;
  end

  % calculate number of subdivisions for the angles alpha,beta,gamma
  res = 2/(points/( maxBeta*maxGamma))^(1/3);

  if  maxAngle < pi * 2 && maxAngle < maxBeta
    res = res * maxAngle; % bug: does not work properly for all syms
  end

else

  res = get_option(varargin,'resolution',5*degree);

end

alphabeta = equispacedS2Grid('resolution',res,...
  'maxTheta',maxBeta,'minRho',minAlpha,'maxRho',minAlpha+maxAlpha,...
  no_center(res),'restrict2minmax');

ap2 = round(2*maxGamma/res);

[beta,alpha] = polar(alphabeta); %#ok<POLAR>

% calculate gamma shift
re = cos(beta).*cos(alpha) + cos(alpha);
im = -(cos(beta)+1).*sin(alpha);
dGamma = atan2(im,re);
dGamma = repmat(reshape(dGamma,1,[]),ap2,1);
gamma = -maxGamma + (0:ap2-1) * 2 * maxGamma / ap2;

% arrange alpha, beta, gamma
gamma  = dGamma+repmat(gamma.',1,length(alphabeta));
alpha = repmat(reshape(alpha,1,[]),ap2,1);
beta  = repmat(reshape(beta,1,[]),ap2,1);

ori = orientation.byEuler(alpha,beta,gamma,'ZYZ',CS,SS,varargin{:});

gamma = S1Grid(gamma,-maxGamma+dGamma(1,:),...
  maxGamma+dGamma(1,:),'periodic','matrix');

res = 2 * maxGamma / ap2;

% eliminate 3 fold symmetry axis of cubic symmetries
% TODO: this should be done better!!
ind = checkOutsideFR(ori,CS,SS);

if nnz(ind) ~= 0
  % eliminate those rotations
  ori = ori(~ind);

  % eliminate from index set
  gamma = subGrid(gamma,~ind);
  alphabeta  = subGrid(alphabeta,GridLength(gamma)>0);
  gamma(GridLength(gamma)==0) = [];

end


S3G = SO3Grid(ori,alphabeta,gamma,'resolution',res);

if check_option(varargin,'maxAngle')
  center = get_option(varargin,'center',quaternion.id);
  S3G = subGrid(S3G,center,maxAngle);
end

% store for later use
tmp.S3G = S3G;
tmp.maxAngle = maxAngle;
tmp.center = center;

end

% ----------------------------------------------------------------
function s = no_center(res)

if mod(round(2*pi/res),2) == 0
  s = 'no_center';
else
  s = '';
end
end

% ---------------------------------------------------------------
function ind = checkOutsideFR(q,cs,ss)
% the Euler angles cover the fundamental region of cubic symmetries three times

ind = false(length(q),1);
if ~any(strcmp(cs.LaueName,{'m-3m','m-3'})), return; end

if all(any(abs(dot_outer(quaternion(ss),quaternion(cs))) > 1-1e-6,2))

  % the symmetries of ss map the region about the identity onto itself
  n = vector3d([1 1 1 1 -1 -1 -1 -1],[1 1 -1 -1 1 1 -1 -1],[1 -1 1 -1 1 -1 1 -1]);
  h = sqrt(3)/3 * ones(1,8);
  if strcmp(cs.LaueName,'m-3m')
    n = [n,xvector,-xvector,yvector,-yvector,zvector,-zvector];
    h = [h,(sqrt(2)-1) * ones(1,6)];
  end
  ind = any(dot_outer(Rodrigues(q),normalize(n)) > h,2);

else

  % otherwise take the 4 fold axis closest to the specimen Z direction
  r = inv(q) * zvector;
  ind(:) = max(abs(r.x(:)),abs(r.y(:))) > r.z(:) + 1e-10;

end

end
