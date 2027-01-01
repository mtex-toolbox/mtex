function SO3F = rotate(SO3F,rot,varargin)
% rotate function on SO(3) by a rotation
%
% Syntax
%   SO3F = rotate(SO3F,rot)
%   SO3F = rotate(SO3F,rot,'right')
%
% Input
%  SO3F - @SO3FunComposition
%  rot  - @rotation, @orientation
%
% Output
%  SO3F - @SO3FunComposition
%
% See also
% SO3FunHandle/rotate_outer

for i = 1:length(SO3F.components)
  SO3F.components{i} = SO3F.components{i}.rotate(rot,varargin{:});  
end
