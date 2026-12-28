function S2F = angle(sVF1,sVF2,varargin)
%
% syntax
%  f = angle(sVF,v)
%  f = angle(sVF1,sVF2)
%
% Input
%  sAF,sVF1,sVF2 - @S2VectorField
%  v    - @vector3d
%
% Output
%  f - @S2FunHandle
%

if isa(sVF2,'vector3d')
  f = @(v) angle(sVF1.eval(v),sVF2,varargin{:});
else
  f = @(v) angle(sVF1.eval(v(:)),sVF2.eval(v(:)),varargin{:});
end

S2F = S2FunHandle(f);

end
