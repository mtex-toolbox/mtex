function [V,C] = calcVoronoi(ori,varargin)
% compute the Voronoi decomposition of the fundamental region of both symmetries
%
% Input
%  ori - @orientation
%
% Output
%  V - Voronoi--Vertices
%  C - Voronoi--Cells containing the index to the Voronoi--Vertex
%
% Flags
%  struct - C as center/vertex incidences and the number of symmetric
%           equivalents sharing each cell
%
% See also
% S2Grid\calcVoronoi voronoin

oR = fundamentalRegion(ori.CS,ori.SS);
ori = ori.project2FundamentalRegion;
nOri = length(ori);

% all symmetric equivalents, the orientations themselves come first
q = reshape(quaternion(ori),[],1);
if ori.antipodal, q = [q;inv(q)]; end
q = q * quaternion(ori.CS.properGroup.rot);
qSym = reshape((quaternion(ori.SS.properGroup.rot) * q).',[],1);

% start with the width of the largest hole between as many random rotations
dist = angle(oR,qSym);
reach = min(15/length(qSym)^(1/3),pi);

while true

  % those close to the fundamental region are the neighbours across the boundary
  q = qSym.subSet(dist < reach);
  q = q .* (-1).^(q.a<0);

  % the 180 degree wall of the fundamental region is glued to itself
  % antipodally, so a neighbour across it is the opposite quaternion
  q = [q; -q.subSet(q.a < sin(reach/2))]; %#ok<AGROW>

  % convhulln keeps one of a set of coincident points - let it stand for them
  [~,firstQ,indQ] = unique(round(squeeze(double(q))*1e10),'rows','stable');
  q = q.subSet(firstQ);

  % compute the Delaunay triangulation
  if length(q)>1e5
    warning('The Voronoi decomposition is calculated. This may take some time.')
  end
  faces = convhulln(squeeze(double(q)));

  % Voronoi-vertices are the intersections of the perpendicular bisector
  edge = @(k) q.subSet(faces(:,k)) - q.subSet(faces(:,1));
  V = cross(edge(4),edge(3),edge(2));

  % a flat tetrahedron has none, its corners get theirs from the others
  isFlat = norm(V) < 1e-8 * norm(edge(2)) .* norm(edge(3)) .* norm(edge(4));
  V = V.subSet(~isFlat);
  faces(isFlat,:) = [];

  % convhulln leaves the side of a facet open - take the outer one
  V = V .* sign(dot(V,q.subSet(faces(:,1)) - sum(q)./length(q)));
  V = V.normalize;

  % Voronoi-vertices around generators
  [center, vertices] = sort(faces(:));
  vertices = mod(vertices-1,length(V))+1;

  % keep the cells of the orientations, each at its own lift
  inc = sparse(center,vertices,1,length(q),length(V));
  [vertices,center] = find(inc(indQ(1:nOri),:).');

  % only equivalents within twice the distance to its vertices cut a cell
  cosV = dot(V.subSet(vertices),q.subSet(indQ(center)));
  if reach == pi || min(cosV) > cos(reach/4), break; end
  reach = min(2*reach,pi);

end

% equivalent orientations and the symmetries that fix one share its cell
mult = accumarray(indQ,1);
mult = mult(indQ(1:nOri));

if check_option(varargin,'struct')
  C = struct('center',center,'vertices',vertices,'mult',mult);
else % convert to cell list of vertices
  C = cell(nOri,1);
  last = [0;find(diff(center));length(center)];
  for k=1:length(last)-1
    ndx = last(k)+1:last(k+1);
    C{center(ndx(1))} = vertices(ndx);
  end
end

end
