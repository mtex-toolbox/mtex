function check_fundamentalRegion
% project2FundamentalRegion must reproduce the misorientation angle
%
% For o1 with symmetry CS1 and o2 with CS2, the rotation angle of
% project2FundamentalRegion(inv(q1).*q2, CS2, CS1) has to equal
% angle(o1,o2) - the disorientation angle, i.e. the smallest angle over all
% symmetrically equivalent representations.
%
% This file used to loop over crystalSymmetry(1) .. crystalSymmetry(11).
% That numeric point group id constructor no longer exists, so the file
% failed on develop with "First argument must be text" and had silently
% stopped testing anything at all. Ids 1 to 11 were in any case only the
% triclinic and monoclinic groups - everything of order at most 4, per
% geometry/@symmetry/private/pointGroupList.m, where 222 is id 12 - so
% cubic, hexagonal, trigonal and tetragonal were never covered. That is why
% it was cheap.
%
% It now runs over all 11 Laue classes. The bulk is same-symmetry
% misorientations, which is both the common case and the one where the
% higher symmetries make the projection actually hard. A handful of
% cross-symmetry pairs cover the two-symmetry branch, i.e. a phase boundary.
%
% See also
% quaternion/project2FundamentalRegion orientation/angle

rng(0)

% the 11 Laue classes
laue = {'-1','2/m','mmm','4/m','4/mmm','-3','-3m','6/m','6/mmm','m-3','m-3m'};

N = 500;
tol = 1e-10;

% -- same symmetry, all 11 classes ----------------------------------------
for k = 1:numel(laue)
  cs = crystalSymmetry(laue{k});
  checkPair(cs,cs,N,tol,laue{k});
end

% -- two different symmetries, i.e. a phase boundary ----------------------
% a few representative pairs, angle() on mismatched symmetries prints both
cross = {'m-3m','-3m'; '6/mmm','2/m'; '4/mmm','-1'; 'mmm','m-3'};

for k = 1:size(cross,1)
  cs1 = crystalSymmetry(cross{k,1});
  cs2 = crystalSymmetry(cross{k,2});
  checkPair(cs1,cs2,N,tol,[cross{k,1} ' x ' cross{k,2}]);
end

checkMemo;
checkVoronoi;
checkEulerRegion;
checkSO3Grid;

disp('check_fundamentalRegion: passed')

end

% =========================================================================
function checkMemo
% symmetry/fundamentalRegion remembers the regions it computed - the memo
% has to hand back what the computation would, and must never confuse two
% symmetries that differ
%
% The key is built from the rotations, the lattice, the plotting convention
% and the name, never from the point group id: two symmetries of the same
% id can be aligned differently or sit on a different lattice, which is
% exactly how the inverse pole figure color key cache went stale. Anything
% dropped from that key shows up here as one of the two regions below
% coming back for the other.

pg = {'-1','mmm','4/mmm','-3m','6/mmm','m-3m','321','23'};
opt = { {}, {'antipodal'}, {'pointGroup'}, {'axisAngle','Sections',6} };

for i = 1:numel(pg)
  for k = 1:numel(opt)

    cs = crystalSymmetry(pg{i},'mineral','A');

    clear fundamentalRegion % cold
    [oR1,dcs1,n1] = fundamentalRegion(cs,cs,opt{k}{:});
    [oR2,dcs2,n2] = fundamentalRegion(cs,cs,opt{k}{:}); % from the memo

    % eqTol, not == : phaseItem seals eq to handle identity, so two equal
    % symmetries are never == unless they are the same object
    lbl = [pg{i} ' ' strjoin(cellfun(@num2str,opt{k},'uniformOutput',false),' ')];
    assert(isequal(fpRegion(oR1),fpRegion(oR2)) && n1 == n2 && eqTol(dcs1,dcs2), ...
      'check_fundamentalRegion: the memo changed the region for %s',lbl);

    % the single symmetry syntax, and the pair with a specimen symmetry -
    % the latter has no lattice, which a key hashing one crashes on
    clear fundamentalRegion
    a = fpRegion(fundamentalRegion(cs,opt{k}{:}));
    assert(isequal(a,fpRegion(fundamentalRegion(cs,opt{k}{:}))), ...
      'check_fundamentalRegion: the memo changed the region for %s, one symmetry',lbl);

    clear fundamentalRegion
    b = fpRegion(fundamentalRegion(cs,specimenSymmetry,opt{k}{:}));
    assert(isequal(b,fpRegion(fundamentalRegion(cs,specimenSymmetry,opt{k}{:}))), ...
      'check_fundamentalRegion: the memo changed the region for %s, specimen symmetry',lbl);
  end
end

% symmetries that differ must not share an entry - each region has to equal
% the one computed for it alone
variants = {crystalSymmetry('321',[1 1 2],'mineral','Quartz'), ...
  crystalSymmetry('321',[1 1 2],'X||a','mineral','Quartz'), ...
  crystalSymmetry('321',[1 1 2],'mineral','Other'), ...
  crystalSymmetry('321',[1 1 3],'mineral','Quartz'), ...
  crystalSymmetry('622',[1 1 2],'mineral','Quartz')};

clear fundamentalRegion
shared = cellfun(@(cs) {fpRegion(fundamentalRegion(cs,cs))},variants);

for k = 1:numel(variants)
  clear fundamentalRegion
  alone = fpRegion(fundamentalRegion(variants{k},variants{k}));
  assert(isequal(shared{k},alone), ...
    'check_fundamentalRegion: the memo confused the symmetry variant %d',k);
end

% and the region has to carry the symmetry it was asked for, not the one of
% whatever entry happened to be there first
clear fundamentalRegion
fundamentalRegion(variants{1},variants{1});
oR = fundamentalRegion(variants{3},variants{3});
assert(strcmp(char(oR.CS1.mineral),'Other'), ...
  'check_fundamentalRegion: the memo returned a region of the wrong symmetry');

end

% -------------------------------------------------------------------------
function f = fpRegion(oR)
% everything a fundamental region is - the bounding quaternions, the
% vertices and the faces, in a form that isequal can compare

f = {sortrows(round([oR.N.a(:),oR.N.b(:),oR.N.c(:),oR.N.d(:)],9)), ...
  sortrows(round([oR.V.a(:),oR.V.b(:),oR.V.c(:),oR.V.d(:)],9)), ...
  sort(cellfun(@numel,oR.F)), oR.antipodal};

end

% =========================================================================
function checkEulerRegion
% every orientation has an equivalent one in the region of Euler angles, for
% every direction of the 2-fold axes

S = {crystalSymmetry('211'), crystalSymmetry('121'), crystalSymmetry('222'), ...
  crystalSymmetry('321',[1 1 2],'X||a*'), crystalSymmetry('321',[1 1 2],'X||a'), ...
  crystalSymmetry('312',[1 1 2],'X||a*'), crystalSymmetry('312',[1 1 2],'X||a'), ...
  crystalSymmetry('432')};

for i = 1:numel(S)
  for j = 1:numel(S)-1
    for conv = {'Bunge','ABG'}

      s = symmetrise(orientation.rand(50,S{i},S{j}));
      [maxPhi1,maxPhi,maxPhi2] = fundamentalRegionEuler(S{i},S{j},conv{1});
      euler = mod(Euler(s(:),conv{1}),2*pi);
      isIn = reshape(all(euler <= [maxPhi1,maxPhi,maxPhi2] + 1e-6,2),size(s));

      assert(all(any(isIn,1)), ...
        'check_fundamentalRegion: the %s region of %s (%d) x %s (%d) is not complete', ...
        conv{1},S{i}.pointGroup,i,S{j}.pointGroup,j)
    end
  end
end

end

% =========================================================================
function checkSO3Grid
% equispacedSO3Grid leaves no gap in the fundamental region and covers it
% once, and the lookups on the grid agree with the full search

abc = [1 1 2];
S321 = crystalSymmetry('321',abc,'X||a');
S312 = crystalSymmetry('312',abc,'X||a*');
sym = @(varargin) cellfun(@crystalSymmetry,varargin,'UniformOutput',false);
pairs = {sym('211','211'), {crystalSymmetry('121'),S321}, {S321,S312}, sym('1','222'), ...
  sym('622','622'), sym('23','3'), sym('432','622'), sym('432','222'), ...
  sym('432','1')};

res = 15*degree;
for k = 1:numel(pairs)

  [cs,ss] = deal(pairs{k}{:});
  lbl = sprintf('%s x %s (%d)',cs.pointGroup,ss.pointGroup,k);
  ori = orientation.rand(500,cs,ss);

  S3G = equispacedSO3Grid(cs,ss,'resolution',res);
  checkLookup(S3G,ori,res,lbl);

  % a single point has the volume res^3 in units of 8*pi^2
  ratio = length(S3G) * numSym(cs.properGroup) * numSym(ss.properGroup) * res^3 / (8*pi^2);
  assert(ratio > 0.75 && ratio < 1.45, 'check_fundamentalRegion:gridSize', ...
    'equispacedSO3Grid: %s has %.2f times the nodes the region needs',lbl,ratio);

end

% a cubic symmetry on the left, the grid covers the region three times
cs = crystalSymmetry('432');
checkLookup(equispacedSO3Grid(cs,cs,'resolution',res),orientation.rand(500,cs,cs),res,'432 x 432');

% the ball about the identity, where alpha covers only a part of the circle
[cs,ss] = deal(crystalSymmetry('1'),crystalSymmetry('112'));
S3G = equispacedSO3Grid(cs,ss,'maxAngle',100*degree,'resolution',res);
ori = orientation.byAxisAngle(vector3d.rand(100),85*degree*rand(100,1).^(1/3),cs,ss);
checkLookup(S3G,ori,res,'ball, 1 x 112');
assert(max(angle(S3G(:),orientation.id(cs,ss))) < 100*degree + 1e-6, ...
  'check_fundamentalRegion:gridBall','equispacedSO3Grid: nodes outside of the ball');

end

% -------------------------------------------------------------------------
function checkLookup(S3G,ori,res,lbl)
% the nearest node, and all nodes within a radius

d = dot_outer(orientation(S3G),ori);
gap = 2*acos(min(max(d,[],1),1));
assert(max(gap) < 1.2*res, 'check_fundamentalRegion:gridGap', ...
  'equispacedSO3Grid: %s leaves a gap of %.0f degree',lbl,max(gap)/degree);

radius = 1.5*res;
isNear = d > cos(radius/2);
assert(isequal(full(find(S3G,ori,radius)),isNear), 'check_fundamentalRegion:gridFind', ...
  'SO3Grid/find: %s misses nodes within the radius',lbl);

dGrid = full(dot_outer(S3G,ori,'epsilon',radius));
assert(max(abs(dGrid(:) - d(:).*isNear(:))) < 1e-6, 'check_fundamentalRegion:gridDot', ...
  'SO3Grid/dot_outer: %s differs from the dot product of the orientations',lbl);

id = find(S3G,ori);
dist = angle(S3G(id),ori);
excess = max(dist(:) - gap(:));
assert(excess < 0.35*res, 'check_fundamentalRegion:gridNearest', ...
  'SO3Grid/find: %s takes a node %.1f degree farther than the nearest',lbl,excess/degree);

end

% =========================================================================
function checkPair(cs1,cs2,N,tol,lbl)

q1 = quaternion.rand(N);
q2 = quaternion.rand(N);

o1 = orientation(q1,cs1,specimenSymmetry);
o2 = orientation(q2,cs2,specimenSymmetry);

% @quaternion/project2FundamentalRegion returns one output, take the angle from it
q = project2FundamentalRegion(inv(q1).*q2,cs2,cs1);
omega = angle(q,quaternion.id);

% it must be the disorientation angle
omega2 = angle(o1,o2);
err = max(abs(omega(:) - omega2(:)));
assert(err < tol, ...
  ['check_fundamentalRegion: %s - project2FundamentalRegion and angle ' ...
   'disagree by up to %.3g degree'], lbl, err/degree)

% the disorientation is the smallest of the equivalents, so it can never
% exceed the plain rotation angle
wPlain = angle(inv(q1).*q2,quaternion.id);
assert(all(omega(:) <= wPlain(:) + tol), ...
  'check_fundamentalRegion: %s - the projected angle exceeds the unprojected one', lbl)

% and past triclinic it has to actually reduce some of them
if length(cs1.properGroup.rot) * length(cs2.properGroup.rot) > 1
  assert(any(omega(:) < wPlain(:) - 1e-6), ...
    ['check_fundamentalRegion: %s - the projection changed no angle at all, ' ...
     'so this case proves nothing'], lbl)
end

end

% =========================================================================
function checkVoronoi
% the Voronoi cells of orientations fill the fundamental region of both
% symmetries, which grain exchange halves

cube = crystalSymmetry('432');
cases = {{crystalSymmetry('1'),specimenSymmetry,false}, {cube,specimenSymmetry,false}, ...
  {cube,specimenSymmetry('222'),false}, {cube,cube,false}, {cube,cube,true}};

for k = 1:numel(cases)

  [cs,ss,antipodal] = deal(cases{k}{:});

  % the first one is fixed by all common symmetries
  ori = [orientation.id(cs,ss); orientation.rand(200,1,cs,ss)];
  ori.antipodal = antipodal;

  vol = 8*pi^2 / numSym(cs.properGroup) / numSym(ss.properGroup) / (1+antipodal);
  ratio = sum(calcVoronoiVolume(ori)) / vol;

  assert(abs(ratio-1) < 0.03, 'check_fundamentalRegion:voronoi', ...
    '%s x %s, antipodal %d: the Voronoi cells fill %.2f times the fundamental region', ...
    cs.pointGroup, ss.pointGroup, antipodal, ratio);

end

% rotations have a decomposition of their own, rotations and their inverses
% many flat tetrahedra
rot = rotation.rand(60,1);
rot = [rot; inv(rot)];
w = calcVoronoiVolume(rot);
wOri = calcVoronoiVolume(orientation(rot,crystalSymmetry('1'),specimenSymmetry));
assert(max(abs(w./wOri-1)) < 1e-6, 'check_fundamentalRegion:voronoiRotation', ...
  'the Voronoi cells of rotations and of orientations without symmetry differ');

% four edges meet in every vertex
[V,~,E] = calcVoronoi(quaternion.rand(60,1));
assert(size(E,1) == 2*length(V), 'check_fundamentalRegion:voronoiEdges', ...
  '%d edges between %d vertices of the Voronoi cells', size(E,1), length(V));

end
