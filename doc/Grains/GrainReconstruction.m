%% Grain Reconstruction
%
%%
% A *grain* is a phase-homogeneous, spatially connected region of EBSD
% pixels produced by segmentation. A phase change between neighbouring
% pixels is always a grain boundary. Within one phase, the usual
% segmentation rule asks whether the orientations differ by more than a
% chosen angle. The command that applies these rules is
% <EBSD.calcGrains.html |calcGrains|>.
%
% This page assumes that you can select and plot an <EBSDAnalysis.html EBSD
% map>. If the angle between two orientations is new to you, first see
% <MisorientationTheory.html Misorientation Theory>.
%
% Three settings shape the result. They are the boundary misorientation
% angle, the treatment of measurements that could not be indexed, and the
% minimum number of pixels returned as a grain. They are segmentation
% choices, not properties measured independently from the specimen. We take
% them one at a time on a map that exercises all three.

% import the data
plottingConvention.default('y↑→x');
mtexdata forsterite silent

% restrict it to a subregion of interest
ebsd = ebsd(inpolygon(ebsd,[5 2 10 5]*10^3))

% make a phase plot
plot(ebsd,'micronbar','off')

%%
% The colours are the phases: forsterite, enstatite and diopside. The white
% speckle is the first phase in the displayed summary, |notIndexed|. Its
% diffraction patterns could not be indexed. One measurement in five on this
% map is notIndexed. Most lie where boundaries will be reconstructed.

%% A first reconstruction
%
% We choose a 10 degree threshold and leave |'alpha'| and |'minPixel'| at
% their defaults. The displayed @grain2d summary is useful here: it reports
% the number of grains and their phases.

grains = calcGrains(ebsd,'angle',10*degree)

%%
% Each grain is one entry of the list, with its own phase, mean orientation,
% size and shape. The boundaries are stored separately in
% |grains.boundary|.
%
% MTEX first partitions the measured surface into one spatial cell per
% measurement. Neighbouring cells are then connected or separated by the
% segmentation rule, and connected cells are collected into grains. On this
% regular grid, the cell edges lie between measurement points. The
% boundaries therefore follow the grid in steps, the *staircase effect*.
% This is a property of the reconstruction, not of the material, and it
% biases measurements such as boundary length and direction. The command
% <grain2d.smoothBoundary.html |smoothBoundary|> removes the steps without
% moving a boundary across the centre of a pixel next to it. We compare the
% two on a part of the map.

region = [5 2 2 1.5]*10^3;
ebsdSub = ebsd(inpolygon(ebsd,region));

newMtexFigure('layout',[1,2])
plot(ebsdSub,'micronbar','off'), legend off
hold on
plot(grains.boundary,'linewidth',1.5)
hold off
xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])
mtexTitle('as reconstructed')

grains = smoothBoundary(grains);

nextAxis
plot(ebsdSub,'micronbar','off'), legend off
hold on
plot(grains.boundary,'linewidth',1.5)
hold off
xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])
mtexTitle('smoothed')

%%
% On the left every boundary runs along the pixel edges. On the right the
% steps are gone, while the course of each boundary remains. There is
% rarely a reason to keep the staircase, so every reconstruction on this
% page is smoothed. How far to smooth and which filter to use are the
% subject of <GrainSmoothing.html Grain Boundary Smoothing>.
%
% Although a fifth of the map is notIndexed, the white pixels on the right
% lie inside the grains: the grains around them have absorbed them. The
% section on |'alpha'| below explains this default behaviour.

%% The threshold angle
%
% The option |'angle'| sets the misorientation above which two neighbouring
% measurements of the same phase are separated by a boundary. Its default is
% 15 degrees. Values between 10 and 15 degrees are long-standing conventions,
% not measurements; see the discussion in <Grains.html the chapter opener>.
% We reconstruct the whole map with four thresholds.

threshold = [2 5 10 15];
newMtexFigure('layout',[2,2])
for k = 1:4
  if k > 1, nextAxis, end
  g = smoothBoundary(calcGrains(ebsd,'angle',threshold(k)*degree));
  plot(ebsd,'micronbar','off'), legend off
  hold on
  plot(g.boundary,'linewidth',1)
  hold off
  mtexTitle(['$' num2str(threshold(k)) '^{\circ}$'])
end

%%
% The four maps are almost the same. Only at 2 degrees do a few more
% boundaries appear, around small groups of pixels. Neighbouring
% measurements on this map are usually either far below all these
% thresholds or far above them. This is a property of the material, not of
% the algorithm. It does not hold in heavily deformed material, see
% <GrainReconstructionAdvanced.html Grain Boundary Criteria>.

%% Measurements that were not indexed
%
% A notIndexed measurement is not missing from the map. Its diffraction
% pattern could not be indexed, and MTEX records that fact as the degenerate
% phase |notIndexed|. Like any other phase, a connected notIndexed area can
% form a grain with a boundary around it.
%
% Whether this is what you want depends on the region. A one-pixel-wide seam
% along a grain boundary records indexing failure where two lattices
% overlap. Leaving such a seam creates a spurious grain between the indexed
% grains on either side. A wide region between several grains is part of the
% specimen about which nothing is known. It remains a notIndexed grain of
% its own.
%
% The option |'alpha'| controls the spatial closing that distinguishes these
% cases. Its value is a radius in multiples of the pixel spacing. A
% notIndexed area narrower than about |2*alpha| pixel spacings is absorbed by
% the surrounding grains, while a wider area survives. The default is
% |alpha = 3.1|. We darken the notIndexed grains.

alpha = [0 1 3.1];
newMtexFigure('layout',[1,3])
for k = 1:3
  if k > 1, nextAxis, end
  g = smoothBoundary(calcGrains(ebsd,'angle',10*degree,'alpha',alpha(k)));
  plot(ebsdSub,'micronbar','off'), legend off
  hold on
  plot(g.boundary,'linewidth',1.5)
  plot(g('notIndexed'),'FaceColor','black','FaceAlpha',0.35)
  hold off
  xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])
  mtexTitle(['alpha = ' num2str(alpha(k))])
end

%%
% At |alpha = 0| nothing is absorbed. The white pixels between the grains
% are fenced off as dark notIndexed grains, and white seams cut the blue
% forsterite into pieces. A closing radius of one pixel removes almost all
% of them, and the default removes the rest. The white measurements remain
% notIndexed, but they no longer separate the surrounding grains. Where a
% boundary between two grains crosses absorbed pixels, it runs straight
% between the measured pixels on either side. The isolated orange pixels
% keep boundaries on both sides because they are indexed diopside. The
% |'minPixel'| option below deals with such small indexed grains.
%
% Not every wide region is treated alike. A notIndexed region inside a
% single grain is a pore and belongs to that grain whatever |alpha| is, such
% as the long white bar right of centre of the whole map. A crack between
% grains stays open whatever |alpha| is, and the grains stop at its walls.
% How |calcGrains| tells pores, pockets and cracks apart, and how each kind
% is closed with a radius of its own, is the subject of
% <GrainReconstructionCracks.html Cracks, Pores and Pockets>.

%% Small indexed grains
%
% Even with the unindexed seams absorbed, a threshold criterion produces
% grains of one, two or three pixels where a few measurements are
% mis-indexed. On this map the isolated indexed islands are implausible, but
% a small grain can be real in another specimen. Inspect the map before
% choosing a cutoff. The option |'minPixel'| removes an indexed grain below
% the cutoff from the returned list. It marks that grain's measurements
% notIndexed, and the closing with |'alpha'| then shares them out between
% the grains around them, as any other small notIndexed region. We plot the
% grains themselves, coloured by phase.

minPixel = [1 5];
newMtexFigure('layout',[1,2])
for k = 1:2
  if k > 1, nextAxis, end
  g = smoothBoundary(calcGrains(ebsd,'angle',10*degree,'minPixel',minPixel(k)));
  plot(g,'micronbar','off'), legend off
  hold on
  plot(g.boundary,'linewidth',1.5)
  hold off
  xlim(region(1)+[0 region(3)]), ylim(region(2)+[0 region(4)])
  mtexTitle(['minPixel = ' num2str(minPixel(k))])
end

%%
% With |minPixel = 5| the one-pixel grains are gone, and the grains around
% them have closed over their positions. More than half of the indexed
% grains on this map contain fewer than five pixels, yet together they hold
% only about one indexed measurement in one hundred. Removing them changes
% count-based grain statistics greatly, but scarcely the microstructure
% visible in the map. For a quantitative study, report the cutoff and test
% nearby values.
%
% Removing small grains can change the kind of a notIndexed region. At the
% right end of the long white bar, one-pixel grains separate it from a white
% area where three grains meet. With |minPixel = 5| the two join into one
% region that borders three grains. That region is a pocket and remains a
% notIndexed grain, while the bar alone is a pore and is filled.
%
% Two pixels that touch only at a corner share no boundary segment. By
% default |calcGrains| compares such diagonal pairs as well and joins them
% when they pass the criterion. <QuadruplePoints.html Quadruple Points>
% explains why, and what the option |'removeQuadruplePoints',false|
% changes.

%% Keeping map and grains together
%
% |calcGrains| returns a second output: the map with one per-pixel property
% added. The |grainId| property records which grain contains each
% measurement. Almost every map-to-grain operation in this chapter needs it.
% It is therefore worth requesting from the start. Here we select the
% measurements inside the largest grain and plot their orientations.

[grains, ebsd] = calcGrains(ebsd,'angle',10*degree,'minPixel',5);
grains = smoothBoundary(grains);

[~,id] = max(grains.area);
plot(ebsd(grains(id)),ebsd(grains(id)).orientations,'micronbar','off')
hold on
plot(grains(id).boundary,'linewidth',2)
hold off

%%
% The colours vary little, as they should inside one grain, and the white
% gaps are the notIndexed pixels the grain has absorbed. The grain object in
% |ebsd(grains(id))| supplies its stored grain id. That id need not equal
% its position in a shortened or reordered grain list.
% <SelectingGrains.html Selecting Grains> develops this distinction.
%
% A notIndexed pixel that lies entirely inside one grain receives the id and
% the phase of that grain, but no orientation. A pixel that a boundary
% between two grains cuts through belongs to neither of them. It keeps the
% |grainId| 0 and remains notIndexed, as does every pixel outside all grains.
%
% The returned map contains the same measurement positions, but it is not an
% untouched copy of the import. Absorption through |'alpha'| and removal
% through |'minPixel'| rewrite affected phases. Reconstructing grains from
% this returned map a second time is therefore not meaningful.

%% References
%
% * F. Bachmann, R. Hielscher and H. Schaeben, "Grain detection from 2d and
% 3d EBSD data - Specification of the MTEX algorithm", _Ultramicroscopy_ 111
% (2011), 1720-1733,
% <https://doi.org/10.1016/j.ultramic.2011.08.002 doi:10.1016/j.ultramic.2011.08.002>.
% This paper derives the Voronoi-cell reconstruction used by |calcGrains|.
%
% * <https://www.iso.org/standard/74309.html ISO 13067:2020> describes EBSD
% measurement of average grain size. It warns that highly deformed specimens
% require careful interpretation. <https://doi.org/10.1520/E2627-13R19 ASTM
% E2627-13(2019)> applies to fully recrystallised polycrystalline materials.
% Both make reconstruction choices part of the reported measurement method.

%% Next
%
% Continue with <GrainSpatialPlots.html Plotting Grains>, then
% <SelectingGrains.html Selecting Grains>. The latter uses the |grainId|
% relationship established above. The resulting boundary network is the
% subject of <GrainBoundaries.html Grain Boundaries>.
%
% <GrainReconstructionCracks.html Cracks, Pores and Pockets> develops the
% treatment of notIndexed regions: their kinds, a closing radius for each
% kind and the boundaries through the filled regions. A single threshold
% angle fails in heavily deformed material, where the lattice bends inside
% the grains. <GrainReconstructionAdvanced.html Grain Boundary Criteria>
% replaces it by fast multiscale clustering, by phase-dependent or soft
% thresholds, by another per-pixel property or by a criterion of your own.
% <GrainReconstructionMCL.html Markovian Clustering> groups the pixels by
% clustering the weighted pixel graph instead of taking its connected
% components.
