function sVF = cross(sVF, a)
% pointwise cross product of a vector field with a vector field or a direction
%
% Syntax
%
%   sVF = cross(sVF1,sVF2) % cross product of two vector fields
%   sVF = cross(sVF1,v)    % cross product with a fixed direction
%
% Input
%  sVF1 - @S2VectorFieldTri
%  sVF2 - @S2VectorField
%  v    - @vector3d
%
% Output
%  sVF - @S2VectorFieldTri
%

% first should be S2VectorFieldTri
if ~isa(sVF,'S2VectorFieldTri') || isa(a,'S2AxisFieldTri')
  sVF = -cross(a, sVF);
  return
end
  
if isa(a,'vector3d')
  sVF.values = cross(sVF.values, a);
elseif isa(a,'S2VectorFieldTri')
  sVF.values = cross(sVF.values, a.values);
else
  sVF.values = cross(sVF.values, a.eval(sVF.vertices(:)));
end

end
