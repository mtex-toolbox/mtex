function sF = angle(sVF, a, varargin)
% pointwise angle between a vector field and a field or a direction
%
% Syntax
%
%   sF = angle(sVF,sVF2)   % the angle between two fields at every vertex
%   sF = angle(sVF,v)      % the angle to the direction v at every vertex
%
% Input
%  sVF  - @S2VectorFieldTri
%  sVF2 - @S2VectorField
%  v    - @vector3d
%
% Output
%  sF - @S2FunTri
%

% first should be S2VectorFieldTri
if ~isa(sVF,'S2VectorFieldTri'), [sVF,a] = deal(a,sVF); end

if isa(a,'S2VectorFieldTri')
  a = a.values;
elseif ~isa(a,'vector3d')
  a = a.eval(sVF.vertices(:));
end

sF = S2FunTri(sVF.tri, angle(sVF.values, a, varargin{:}));

end
