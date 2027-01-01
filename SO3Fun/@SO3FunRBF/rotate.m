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
%  SO3F - @SO3FunRBF
%  rot  - @rotation, @orientation
%
% Output
%  SO3F - @SO3FunRBF
%
% See also
% SO3FunHandle/rotate_outer

[SO3F.center,n] = rotateNodes(SO3F.center,rot,varargin{:});
SO3F.weights = repmat(SO3F.weights,n,1) / n;

end
