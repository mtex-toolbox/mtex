function rho = rhoPerpZ(cs)
% polar angle of a two-fold axis perpendicular to Z, empty if there is none
%
% All further two-fold axes perpendicular to Z follow from the rotations
% about Z. The result is cached on the symmetry, see multiplicityZ.

if isempty(cs.rhoPerpZRef)
  axis = cs.rot.axis;
  is2fold = isnull(dot(axis,zvector),1e-4) & isnull(cs.rot.angle-pi,1e-4);
  cs.rhoPerpZRef = {axis.rho(find(is2fold,1))};
end

rho = cs.rhoPerpZRef{1};
