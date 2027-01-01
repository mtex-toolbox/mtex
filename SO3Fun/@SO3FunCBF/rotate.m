function SO3F = rotate(SO3F,rot,varargin)
% rotate function on SO(3) by a rotation
%
% Syntax
%
%   % rotate in specimen coordinates
%   SO3F = rotate(SO3F,rot)
%
%   % rotate in crystal coordinates, e.g. for phase transformation
%   % or reference frame transformation 
%   SO3F = rotate(SO3F,rot,'right')
%
% Input
%  SO3F - @SO3FunCBF
%  rot  - @rotation, @orientation
%
% Output
%  SO3F - @SO3FunCBF
%
% See also
% SO3FunHandle/rotate_outer

CS = SO3F.CS; SS = SO3F.SS;
h = reshape(vector3d(SO3F.h),1,[]);
r = reshape(vector3d(SO3F.r),1,[]);

% the copies of h or r under a lost symmetry become components of their own
if check_option(varargin,'right')
  CS = dropSymmetry(CS,rot,'crystal','ODF');
  if numProper(CS) < numProper(SO3F.CS), h = symmetrise(h,SO3F.CS); end
  n = size(h,1);
  r = repmat(r,n,1);
  h = inv(rotation(rot)) * h;
else
  SS = dropSymmetry(SS,rot,'specimen','ODF');
  if numProper(SS) < numProper(SO3F.SS), r = SO3F.SS.properGroup.rot * r; end
  n = size(r,1);
  h = repmat(h,n,1);
  r = rotation(rot) * r;
end

SO3F.h = h(:);
SO3F.r = r(:);
SO3F.weights = repelem(SO3F.weights ./ n,n,1);
SO3F.CS = CS;
SO3F.SS = SS;

end
