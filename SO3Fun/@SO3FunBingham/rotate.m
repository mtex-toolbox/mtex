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
%  SO3F - @SO3FunBingham
%  rot  - @rotation, @orientation
%
% Output
%  SO3F - @SO3FunBingham, @SO3FunHandle if the symmetry is lost
%
% See also
% SO3FunHandle/rotate_outer

G = rotate_outer(SO3F,rot,varargin{:});

% the copies of the axes under a lost symmetry do not form a Bingham function
if numProper(G.CS) < numProper(SO3F.CS) || numProper(G.SS) < numProper(SO3F.SS)
  SO3F = G;
else
  SO3F.A = rotateNodes(SO3F.A,rot,varargin{:});
end

end
