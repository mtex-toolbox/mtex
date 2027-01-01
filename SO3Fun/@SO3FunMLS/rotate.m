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
%  SO3F - @SO3FunMLS
%  rot  - @rotation, @orientation
%
% Output
%  SO3F - @SO3FunMLS
%
% See also
% SO3FunHandle/rotate_outer

[SO3F.nodes,n] = rotateNodes(SO3F.nodes,rot,varargin{:});
SO3F.values = repmat(SO3F.values,n,1);
SO3F.vor_weights = repmat(SO3F.vor_weights(:),n,1);
SO3F.outlierIndicators = repmat(SO3F.outlierIndicators,n,1);

% the auxiliary grid has the symmetry of the nodes
if ~isempty(SO3F.auxgrid), SO3F = SO3F.init_auxgrid; end

end
