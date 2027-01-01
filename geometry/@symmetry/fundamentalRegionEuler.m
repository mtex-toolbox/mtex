function  [maxPhi1,maxPhi,maxPhi2] = fundamentalRegionEuler(cs,ss,varargin)
% get the fundamental region in Euler angles
%
% Syntax
%
%   [maxPhi1,maxPhi,maxPhi2] = fundamentalRegionEuler(cs)
%   [maxPhi1,maxPhi,maxPhi2] = fundamentalRegionEuler(cs,ss)
%
% Input
%  cs - @crystalSymmetry
%  ss - @specimenSymmetry
%
% Output
%  maxPhi1 - maximum Euler angle phi_1
%  maxPhi  - maximum Euler angle Phi
%  maxPhi2 - maximum Euler angle phi_2
%
% See also
% symmetry.fundamentalRegion symmetry.fundamentalSector


if check_option(varargin,'complete')
  maxPhi1 = 2*pi;
  maxPhi = pi;
  maxPhi2 = 2*pi;
  return
end

% Note that specimenSymmetry('23') does not exist and consequently does not work

if nargin == 1, ss = specimenSymmetry.default; end

% are there 2-fold axes perpendicular to Z
isPerpZ = ~[isempty(rhoPerpZ(ss)),isempty(rhoPerpZ(cs))];

maxPhi1 = 2*pi/ss.multiplicityZ;
if all(isPerpZ), maxPhi1 = maxPhi1/2; end

maxPhi2 = 2*pi/cs.multiplicityZ;

maxPhi = pi;
if any(isPerpZ), maxPhi = pi/2; end

if check_option(varargin,'equispacedSO3Grid')

  % for antipodal symmetry we can reduce either phi1 or phi2 to one half
  % TODO: This is not working generally
  % if check_option(varargin,'antipodal'), maxPhi2 = maxPhi2 / 2; end
  if check_option(varargin,'SO3Grid') && cs.Laue.id == 45
    maxPhi = pi/3;
  end
  return

end

% a 2-fold axis of polar angle rho0 reflects the first and the third Euler angle at zero
rho0 = pi/2 * check_option(varargin,{'ABG','Matthies','ZYZ','nfft'});
isReflection = @(s) abs(sin(s.multiplicityZ*(rhoPerpZ(s)-rho0))) < 1e-3;

% without such an axis in ss we can not reduce phi1 and Phi at the same time
if all(isPerpZ) && ~isReflection(ss)
  maxPhi = pi;
  if isReflection(cs)
    maxPhi2 = maxPhi2/2;
  else
    maxPhi1 = 2*maxPhi1;
    maxPhi2 = maxPhi2/4;
  end
end

% for antipodal symmetry we can reduce either phi1 or phi2 to one half
% TODO: This is not working generally
% if check_option(varargin,'antipodal'), maxPhi2 = maxPhi2 / 2; end

if check_option(varargin,'SO3Grid') && cs.Laue.id == 45
  maxPhi = pi/3;
end

end