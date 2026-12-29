function check_S2VectorField
% dot and angle of S2 vector fields against dot and angle of their values
%
% One field per representation, none of them of unit length.
%
% See also
% S2VectorField/angle S2VectorField/dot S2VectorFieldTri/angle

nodes = equispacedS2Grid('resolution',15*degree);
nodes = vector3d(nodes(:));

fun = @(v) 2*cross(v,zvector) + v;
F = {S2VectorFieldHarmonic.quadrature(fun,'bandwidth',8), ...
  S2VectorFieldHandle(@(v) v + 3*xvector), ...
  S2VectorFieldTri(nodes,fun(nodes))};

for op = {@dot,@angle}
  for i = 1:numel(F)

    v = F{i}.eval(nodes);
    compare(op{1}(F{i},yvector), op{1}(v,yvector), op{1}, i, 0);

    for j = 1:numel(F)
      compare(op{1}(F{i},F{j}), op{1}(v(:),reshape(F{j}.eval(nodes),[],1)), op{1}, i, j);
    end

  end
end

disp('check_S2VectorField: passed');

  function compare(f,ref,op,i,j)
    err = max(abs(f.eval(nodes) - ref(:)));
    % a harmonic result smooths the kinks of a triangulated field
    assert(err < 0.02,'check_S2VectorField: %s of the fields %d and %d is off by %.2g',func2str(op),i,j,err);
  end

end
