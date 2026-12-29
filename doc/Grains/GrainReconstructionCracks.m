%% Cracks, Pores and Pockets
%
%%
% A map of a natural rock or a sintered material rarely consists of grains
% alone. Wherever no pattern could be indexed, the map is |notIndexed|. On a
% specimen surface that happens at cracks, at pores and where material was
% plucked out during sample preparation. This page shows what |calcGrains|
% does with these regions, how to close the ones that are not of interest,
% how to bridge a crack when the grains on its two sides belong together, and
% where the boundaries run through a filled region. It assumes the basic
% reconstruction from <GrainReconstruction.html Grain Reconstruction>.

%% The data
%
% The map is a thin section of a peridotite, a mantle rock made mainly of
% olivine (forsterite), orthopyroxene (enstatite) and clinopyroxene
% (diopside). The step size is 60 micron, so the map is about 33 mm wide.
% The data are courtesy of David Mainprice, Géosciences Montpellier.

mtexdata peridotite silent

plot(ebsd,'micronbar','off')

%%
% The white regions are |notIndexed|, and they are of several kinds. A
% *crack* crosses the left half of the map from the bottom edge to the top
% edge, wide in its lower part and narrow in its upper part. Round holes
% inside some of the large forsterite grains are *pores*. Irregular gaps
% between several grains are *pockets*. White patches of a few pixels,
% scattered over the whole map, are *specks*. The white regions cut by the
% edge of the map, at the bottom and on the right, are *voids*.

%% The default reconstruction
%
% We reconstruct the grains with a threshold angle of 15 degree and leave
% the treatment of the |notIndexed| regions at its defaults. We darken the
% |notIndexed| grains.

grains = calcGrains(ebsd,'angle',15*degree,'minPixel',5);
grains = smoothBoundary(grains);

plot(ebsd,'micronbar','off')
legend off
hold on
plot(grains.boundary,'linewidth',1.5)
plot(grains('notIndexed'),'FaceColor','black','FaceAlpha',0.35)
hold off

%%
% Each kind has ended up in a different place. The specks and the pores
% are inside the grains: they show white, without a boundary around them,
% and the grain continues around them. The pockets are the darkened regions.
% Each is a |notIndexed| grain of its own, with a boundary to every grain
% around it. The crack and the voids are outside all grains: white regions
% with a boundary along each wall. The crack is whole from its mouth at the
% bottom edge to the top edge, also where it is only a few pixels wide.
%
% This is usually what one wants. A pore is a hole in a grain and its area
% belongs to that grain. A crack is a fracture, so the grains stop at its
% walls. A pocket is material that was not indexed, and it is a question of
% the map whether it should be a grain of its own.

%% The kinds of notIndexed regions
%
% |calcGrains| sorts the |notIndexed| regions into these kinds and treats
% every kind by a rule of its own. The command
% <EBSD.classifyNotIndexed.html |classifyNotIndexed|> takes the options of
% |calcGrains| and returns the kind of every pixel, so we can look at what
% |calcGrains| saw. We plot the kinds in colour over the indexed pixels in
% light grey.

kinds = classifyNotIndexed(ebsd,'angle',15*degree,'minPixel',5);

names = ["pore" "pocket" "crack" "void" "speck"];
color = [0 0.2 0.8; 0.6 0.2 0.8; 1 0 0; 0 0 0; 0.55 0.55 0.55];

plot(ebsd('indexed'),'FaceColor',[0.9 0.9 0.9],'micronbar','off')
legend off
hold on
for k = 1:5
  plot(ebsd(kinds == names(k)),'FaceColor',color(k,:),'DisplayName',names(k))
end
hold off

%%
% The whole crack is one red band, from its mouth at the bottom edge to the
% top edge. The round pores inside the large grains are blue, the pockets
% between the grains are purple and the regions cut by the map edge are
% black. The grey specks are everywhere; they make up more than half of all
% |notIndexed| pixels.

%% The kinds up close
%
% We zoom in on one example of each kind, with the phases around it and the
% boundaries of the default reconstruction.

centre = [9720 16440; 22440 2700; 840 16200; 6400 14600; 15300 3800; 19140 8580];
label = ["pore" "pocket" "void" "crack, wide" "crack, narrow" "pore"];

newMtexFigure('layout',[2,3])
for j = 1:6
  if j > 1, nextAxis, end
  region = [centre(j,:)-1800 3600 3600];
  in = inpolygon(ebsd,region);
  ebsdSub = ebsd(in);
  kindsSub = kinds(in);
  plot(ebsdSub,'micronbar','off')
  hold on
  for k = 1:5
    plot(ebsdSub(kindsSub == names(k)),'FaceColor',color(k,:))
  end
  plot(grains.boundary,'linewidth',1.5)
  hold off
  legend off
  xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])
  mtexTitle(char(label(j)))
end

%%
% Each kind is told apart by what surrounds it. A pore is a compact hole
% with a single grain all around it, so no boundary touches it. A pocket
% lies between several grains, and their boundaries end on its rim. A void
% is cut by the edge of the map. A crack is long and thin and runs between
% the grains, whether it is wide or only a few pixels across. The grey
% specks are small enough for the closing with |alpha| to fill them. The
% exact rules are given at the end of this page.
%
% Each kind is closed with a radius of its own, in pixels. A region
% narrower than twice its radius is filled, a wider one keeps its core.
%
% * Specks are what the radius |alpha| fills, 3.1 pixels by default, as in
% <GrainReconstruction.html Grain Reconstruction>.
% * Pores are closed with |'alphaPore'|, which is |inf| by default: a pore
% is filled whatever its size.
% * Pockets are closed with |'alphaPocket'|, which is |alpha| by default: a
% pocket that |alpha| leaves open stays open.
% * Cracks are closed with |'alphaCrack'|, which is 0 by default: a crack is
% never closed, not even where it is narrower than |2*alpha|.
% * Voids are never closed.

%% Closing the pockets
%
% Often the pockets are not of interest, and we want a map of grains without
% |notIndexed| grains in between, while the crack stays open. We set
% |'alphaPocket'| to 10, which fills every pocket narrower than 20 pixels.

grainsP = calcGrains(ebsd,'angle',15*degree,'minPixel',5,'alphaPocket',10);
grainsP = smoothBoundary(grainsP);

plot(ebsd,'micronbar','off')
legend off
hold on
plot(grainsP.boundary,'linewidth',1.5)
plot(grainsP('notIndexed'),'FaceColor','black','FaceAlpha',0.35)
hold off

%%
% The pockets have been shared out between the grains around them. Only the
% two widest pockets keep a core as a |notIndexed| grain, and
% |'alphaPocket',inf| fills those as well. The crack is as open as before.

%% Boundaries through the filled regions
%
% Where several grains meet in a filled pocket, their boundaries have to run
% through it, and no measurement says where. By default |calcGrains| draws
% the shortest boundaries the filled region allows. Every boundary is
% straight between the corners of measured pixels it has to bend around.
% Three boundaries meet at 120 degrees wherever no pixel is in the way. This
% is the network that a boundary energy equal in all directions would form.
%
% The option |'straighten',false| draws the boundaries along the bisectors
% between the measured pixels around the filled region instead. We compare
% the two in one pocket.

grainsB = calcGrains(ebsd,'angle',15*degree,'minPixel',5, ...
  'alphaPocket',10,'straighten',false);
grainsB = smoothBoundary(grainsB);

region = [25600 9800 3600 3600];
ebsdSub = ebsd(inpolygon(ebsd,region));

newMtexFigure('layout',[1,2])

plot(ebsdSub,'micronbar','off')
legend off
hold on
plot(grainsB.boundary,'linewidth',2)
hold off
xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])

nextAxis
plot(ebsdSub,'micronbar','off')
legend off
hold on
plot(grainsP.boundary,'linewidth',2)
hold off
xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])

%%
% On the left, the bisectors bend into the middle of the pocket, where the
% measured pixels are farthest away. On the right, the same grains meet
% along straight boundaries, and the junctions sit where the boundaries
% are shortest. Both reconstructions contain the same grains with the same
% pixels; only the boundaries through the filled cells differ.
%
% A filled region that lies mostly in a gap one pixel wide between two grains
% is a boundary the measurement missed, for example where the beam spanned
% both grains. There the boundary keeps the bisector, the middle of the gap.

%% Bridging the crack
%
% A crack came after the grains, so the pieces on its two sides may be parts
% of one former grain. To count them as one grain, we bridge the crack. We
% set |'alphaCrack'| to 15, which bridges the crack wherever it is narrower
% than 30 pixels. Where the two sides have nearly the same orientation they
% become one grain. Where they differ by more than the threshold angle, a
% new boundary runs through the crack.

grainsC = calcGrains(ebsd,'angle',15*degree,'minPixel',5, ...
  'alphaPocket',10,'alphaCrack',15);
grainsC = smoothBoundary(grainsC);

%%
% We look at the crack in an IPF map, where the colour of a pixel is the
% crystal direction pointing out of the map, as in
% <EBSDIPFMap.html IPF Maps>. Two pieces of one grain have the same colour.
% The boundaries of the reconstruction with the pockets closed are red, the
% new boundaries black.

plot(ebsd,'ipfz','micronbar','off')
legend off
hold on
plot(grainsP.boundary,'linewidth',4,'LineColor','white')
plot(grainsP.boundary,'linewidth',2,'LineColor','red')
plot(grainsC.boundary,'linewidth',2)
hold off

%%
% The red walls of the crack have no black boundary on them any more: the
% grains reach across. Where a grain on the left has the same colour as its
% neighbour on the right, no boundary separates them, and the two pieces
% are one grain. Where the colours differ, a black boundary
% crosses the crack as a straight line between the points where it meets
% the two walls. Only the mouth of the crack at the bottom edge, wider than
% 30 pixels, remains outside all grains.

%% Correcting a kind
%
% The kinds are read from the shape and the surroundings of a region, and
% they can be wrong for a map. |kinds| is a categorical array with one entry
% per pixel, so it can be edited and handed back to |calcGrains| with the
% option |'kinds'|. Every region then takes the kind that its pixels say. To
% treat the crack as a void, for example, so that |'alphaCrack'| leaves it
% alone:
%
%   kinds(kinds == "crack") = "void";
%   grains = calcGrains(ebsd,'angle',15*degree,'minPixel',5,'kinds',kinds);

%% An exact closing
%
% The closing works on the raster of the map, so its disk is a set of
% pixels that only approximates a circle. The flag |'delaunay'| instead
% triangulates the indexed pixels. It keeps every triangle whose
% circumradius is at most the closing radius, which is the alpha complex of
% the indexed pixels. This construction is exact, and the radius of every
% kind applies to it as to the raster closing.

grainsD = calcGrains(ebsd,'angle',15*degree,'minPixel',5, ...
  'alphaPocket',10,'delaunay');
grainsD = smoothBoundary(grainsD);

region = [27060 12480 4800 4800];
ebsdSub = ebsd(inpolygon(ebsd,region));

g = {grainsP, grainsD};
label = ["raster closing" "alpha complex"];

newMtexFigure('layout',[1,2])
for j = 1:2
  if j > 1, nextAxis, end
  plot(ebsdSub,'micronbar','off')
  hold on
  plot(g{j}.boundary,'linewidth',1.5)
  plot(g{j}('notIndexed'),'FaceColor','black','FaceAlpha',0.35)
  hold off
  legend off
  xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])
  mtexTitle(char(label(j)))
end

%%
% The two constructions differ only for regions about as wide as twice the
% radius. This pocket is one of them. The raster closing leaves its core
% open as a |notIndexed| grain. The alpha complex, whose radius is 2.2
% pixels by default, keeps a narrow passage from the pocket to the void at
% the bottom edge open. The pocket then belongs to the void and lies
% outside all grains.

%% Missing measurements
%
% A |notIndexed| pixel and an absent grid position have different
% experimental meanings. The first is a real measurement whose pattern
% could not be indexed; the second has no retained measurement. The
% reconstruction treats both as positions without an indexed orientation,
% so the closings act on both. Deleting measurements therefore creates a gap
% for the reconstruction; it does not assign orientations there. To estimate
% orientations inside pores and cracks rather than only assigning them to
% grains, see <EBSDFilling.html Fill Missing Data in Orientation Maps>.

%% How the kinds are told apart
%
% The closing with |alpha| fills every |notIndexed| region narrower than
% |2*alpha| pixels; what it fills are the specks. What it leaves open are
% the thick parts of the white regions, and each of them gets its kind from
% its shape and its surroundings, in this order. A region that is long
% compared with its area and walled by grains is a crack: the square of its
% longest diameter is at least five times its area, and at least half of its
% boundary runs along grains. A region touching the edge of the map is a
% void. A region whose rim is held by one grain is a pore: at least 85
% percent of the indexed pixels around it are connected by the same
% criterion that |calcGrains| uses to join pixels into grains. Every other
% region is a pocket. Finally, whatever lies between two pieces of a crack,
% joined to both by |notIndexed| pixels, counts as part of the crack, so
% that a crack stays whole where it widens and where it narrows. The second
% output of |classifyNotIndexed| is a table of these measures, one row per
% region.
%
% A closing can cut a region apart, and a piece it leaves open may then be
% of another kind. The kinds are therefore decided again on the regions left
% open, until no pixel changes. A chamber that the crack closing cuts off
% inside one grain becomes a pore, and is filled.

%% References
%
% * F. Bachmann, R. Hielscher, and H. Schaeben,
% <https://doi.org/10.1016/j.ultramic.2011.08.002 Grain Detection from 2d
% and 3d EBSD Data---Specification of the MTEX Algorithm>,
% _Ultramicroscopy_ 111 (2011), 1720--1733. This paper derives the Voronoi
% reconstruction used by |calcGrains|, including the closing of
% |notIndexed| regions.
% * H. Edelsbrunner, D. G. Kirkpatrick, and R. Seidel,
% <https://doi.org/10.1109/TIT.1983.1056714 On the Shape of a Set of Points
% in the Plane>, _IEEE Transactions on Information Theory_ 29 (1983),
% 551--559. This paper introduces the alpha shapes behind |'delaunay'|.
% * P. Soille,
% <https://doi.org/10.1007/978-3-662-05088-0 _Morphological Image Analysis:
% Principles and Applications_>, 2nd ed., Springer, 2003. The chapters on
% dilation, erosion, opening, and closing provide the image-processing basis
% for the raster closing.

%% Next
%
% <GrainReconstructionAdvanced.html Grain Boundary Criteria> replaces the
% threshold angle that decides which pixels join, and
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures> applies it to heavily deformed material. <GrainMerge.html Merging Grains> explains merging
% grains by other criteria, such as a twin relationship, and how an
% inclusion is merged into the grain around it.
% <GrainSmoothing.html Grain Boundary Smoothing> compares the smoothing
% filters.
