function [ori,n] = rotateNodes(ori,rot,varargin)
% rotate the nodes of a function on SO(3) together with their symmetric copies
%
% A node of a symmetric function stands for all symmetrically equivalent
% ones. If the rotated function does not have the symmetry, these copies
% become nodes of their own. The same applies to the inverse nodes of an
% antipodal function.
%
% Syntax
%   [ori,n] = rotateNodes(ori,rot)
%   [ori,n] = rotateNodes(ori,rot,'right')
%
% Input
%  ori - @orientation
%  rot - @rotation, @orientation
%
% Output
%  ori - @orientation, n rotated copies of the list of nodes one below the other
%  n   - number of copies, 1 if the symmetry is kept
%
% See also
% dropSymmetry SO3FunRBF/rotate SO3FunMLS/rotate

CS = ori.CS; SS = ori.SS;
nodes = rotation(ori(:));
if ori.antipodal, nodes = [nodes; inv(nodes)]; end

if check_option(varargin,'right')
  CS = dropSymmetry(CS,rot,'crystal','ODF');
  if numProper(CS) < numProper(ori.CS), nodes = nodes * ori.CS.properGroup.rot; end
  nodes = nodes * rotation(rot);
else
  SS = dropSymmetry(SS,rot,'specimen','ODF');
  if numProper(SS) < numProper(ori.SS), nodes = (ori.SS.properGroup.rot * nodes).'; end
  nodes = rotation(rot) * nodes;
end

n = numel(nodes) / max(1,numel(ori));
ori = orientation(nodes(:),CS,SS);

end
