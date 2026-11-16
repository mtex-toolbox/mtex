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
% |grains.boundary| and can be plotted on top of the map by

hold on
plot(grains.boundary,'linewidth',2)
hold off

%%
% The boundaries follow the pixel grid in steps, the *staircase effect*. It
% is an artefact of the reconstruction and biases boundary length and
% direction. <grain2d.smoothBoundary.html |smoothBoundary|> removes the
% steps without moving a boundary across the centre of a pixel.

grains = smoothBoundary(grains);

hold on
plot(grains.boundary,'linewidth',2,'LineColor','red')
hold off

%%
% The red boundaries follow the black ones without the steps. There is
% rarely a reason to keep the staircase, so every reconstruction on this
% page is smoothed. <GrainSmoothing.html Grain Boundary Smoothing> covers
% the filters.
%
% Although a fifth of the map is notIndexed, most white pixels lie inside
% the grains, which have absorbed them. The section on |'alpha'| explains
% this.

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
  nextAxis(k)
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
% pattern could not be indexed, and MTEX records that fact as the
% degenerate phase |notIndexed|. Like any other phase, a connected
% notIndexed area can form a grain with a boundary around it.
%
% Whether this is what you want depends on the region. A one-pixel-wide
% seam along a grain boundary records indexing failure where two lattices
% overlap. Leaving such a seam creates a spurious grain between the indexed
% grains on either side. A wide region between several grains is part of
% the specimen about which nothing is known. It remains a notIndexed grain
% of its own.
%
% The option |'alpha'| controls the spatial closing that distinguishes
% these cases. Its value is a radius in multiples of the pixel spacing. A
% notIndexed area narrower than about |2*alpha| pixel spacings is absorbed
% by the surrounding grains, while a wider area survives. The default is
% |alpha = 3.1|. We darken the notIndexed grains.

alpha = [0 1 3.1];
newMtexFigure('layout',[3,1])

for k = 1:3
  
  nextAxis(k)
  grains = calcGrains(ebsd,'alpha',alpha(k));
  grains = smoothBoundary(grains);

  plot(ebsd,'micronbar','off'), legend off
  hold on
  plot(grains.boundary,'linewidth',1.5)
  plot(grains('notIndexed'),'FaceColor','black','FaceAlpha',0.35)
  hold off
  
  mtexTitle(['alpha = ' num2str(alpha(k))])
end

%%
% At |alpha = 0| nothing is absorbed. White seams cut the blue forsterite
% into pieces and white regions are fenced off as dark notIndexed grains.
% A radius of one pixel removes most of them, the default the rest. The
% white pixels remain notIndexed, but no longer separate the grains. The
% small squares that remain are indexed one-pixel grains.
%
% The long white bar right of centre is a notIndexed grain up to
% |alpha = 1| and filled at the default. It lies inside a single grain,
% and such a *pore* belongs to that grain. A *crack* between grains stays
% open, and the grains stop at its walls. <GrainReconstructionCracks.html
% Cracks, Pores and Pockets> shows how |calcGrains| tells the kinds apart.

%% Small indexed grains
%
% A few mis-indexed measurements become grains of one, two or three pixels,
% the small squares above. On this map they are implausible, but a small
% grain can be real in another specimen. The option |'minPixel'| marks the
% pixels of every indexed grain below the cutoff notIndexed, and the
% closing with |'alpha'| shares them out among the grains around them.

grains = calcGrains(ebsd,'angle',10*degree,'minPixel',5);
grains = smoothBoundary(grains)

plot(ebsd,'micronbar','off')

hold on
plot(grains.boundary,'linewidth',1.5)
hold off


%%
% The squares are gone. More than half of the indexed grains had fewer than
% five pixels, yet they held only about one indexed measurement in a
% hundred. The cutoff changes count-based statistics greatly, but scarcely
% the map. For a quantitative study, report it and test nearby values.
%
% The white bar has a boundary again. The removed one-pixel grains at its
% right end had separated it from a white area where three grains meet.
% Joined, the two border three grains: a *pocket*, which stays a notIndexed
% grain.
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
% measurements inside the largest grain and plot their KAM.

[grains, ebsd] = calcGrains(ebsd,'angle',10*degree,'minPixel',5);
grains = smoothBoundary(grains);

% find the largest grain
[~,id] = max(grains.area);
plot(ebsd(grains(id)),ebsd(grains(id)).KAM,'micronbar','off')
hold on
plot(grains(id).boundary,'linewidth',2,'micronbar','off')
hold off

%%
% The KAM is low across the grain, with a few lines of higher values where
% the orientation changes slightly inside it. The white gaps are absorbed
% notIndexed pixels, which have no orientation. |ebsd(grains(id))| selects
% by the stored grain id, which need not equal the position in a shortened
% or reordered list; <SelectingGrains.html Selecting Grains> develops this.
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

%% Filling the gaps
%
% The absorbed pixels belong to a grain but have no orientation.
% <EBSD.fill.html |fill|> gives each the orientation of the nearest measured
% pixel of its grain, so no orientation crosses a boundary.

ebsd = fill(ebsd,grains);

plot(ebsd(grains(id)),ebsd(grains(id)).KAM,'micronbar','off')
hold on
plot(grains(id).boundary,'linewidth',2)
hold off

%%
% The gaps inside the grain are closed. The white pixels left along its
% edge are cut by the boundary and belong to no grain, so they stay
% notIndexed. The bright pixels at the narrow neck on the lower right are
% filled ones. The two parts of the grain the neck joins differ by about
% nine degrees, and each filled pixel takes the orientation of the part
% nearer to it. <EBSD.smooth.html |smooth|> fills the same
% pixels while it denoises the measured ones. <EBSDFilling.html Fill
% Missing Data in Orientation Maps> compares the two.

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
% kind and the boundaries through the filled regions.
% <GrainReconstructionAdvanced.html Grain Boundary Criteria> replaces the
% threshold by phase-dependent or soft thresholds, by another per-pixel
% property or by a criterion of your own. A single threshold angle fails in
% heavily deformed material, where the lattice bends inside the grains;
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures> closes the subgrain boundaries it leaves open and uses
% fast multiscale clustering.
% <GrainReconstructionMCL.html Markovian Clustering> groups the pixels by
% clustering the weighted pixel graph instead of taking its connected
% components.
