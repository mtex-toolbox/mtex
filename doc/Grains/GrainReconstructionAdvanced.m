%% Grain Boundary Criteria
%
%%
% <GrainReconstruction.html Grain Reconstruction> separates two neighbouring
% pixels of one phase when their misorientation exceeds a threshold angle.
% This page shows how to replace that rule rather than tune its angle. If
% misorientation is new to you, first see
% <MisorientationTheory.html Misorientation Theory>.
%
% It helps to separate |calcGrains| into three operations:
%
% # partition the measured surface into cells
% # assign a connectivity to each pair of neighbouring cells
% # collect connected cells into grains
%
% This page replaces the second operation. The first, which also decides
% how |notIndexed| regions are closed, is the subject of
% <GrainReconstructionCracks.html Cracks, Pores and Pockets>.
% <GrainReconstructionMCL.html Markovian Clustering> replaces the third.
% Denoising orientations and filling missing orientations are separate
% preprocessing decisions; see <EBSDDenoising.html Denoising Orientation
% Maps> and <EBSDFilling.html Fill Missing Data in Orientation Maps>.
%
% We use the same subregion of the forsterite data set as
% <GrainReconstruction.html Grain Reconstruction>.

plottingConvention.default('y↑→x');
mtexdata forsterite silent
ebsd = ebsd(inpolygon(ebsd,[5 2 10 5]*10^3));

%% The grain boundary criterion
%
% A <grainBoundaryCriterion.html |grainBoundaryCriterion|> evaluates arrays
% of neighbouring pixel indices at once. It returns one connectivity per
% pair, from |0| for separated to |1| for fully connected. The discrete angle
% criterion uses three values:
%
% * |1| means no boundary
% * |0.5| means a boundary drawn inside a connected grain
% * |0| means a grain boundary that separates the cells
%
% Without clustering, every positive connectivity joins the graph used to
% form grains. A connectivity at or below |0.5| is also drawn as a boundary.
% A continuous criterion can therefore draw a boundary between two cells that
% remain connected through the grain. The soft-threshold example below makes
% this distinction visible.
%
% Normally <EBSD.calcGrains.html |calcGrains|> constructs a criterion from its
% options. It also accepts a criterion object directly. These calls perform
% the same reconstruction, so their summaries would only repeat one another.

[grainsUniform,ebsdUniform] = ...
  calcGrains(ebsd,'angle',10*degree,'minPixel',5);
[grainsFromObject,ebsdFromObject] = ...
  calcGrains(ebsd,gbcAngle(10*degree),'minPixel',5);

fprintf('Option and criterion object give identical grain ids: %d\n',...
  isequal(ebsdUniform.grainId,ebsdFromObject.grainId));

%%
% MTEX supplies <gbcAngle.html |gbcAngle|>, <gbcSoft.html |gbcSoft|>,
% <gbcCustom.html |gbcCustom|>, <gbcVariants.html |gbcVariants|>, and
% <gbcFMC.gbcFMC.html |gbcFMC|>. The default is |gbcAngle|.
% The criterion |gbcVariants| separates variant ids during
% <MaParentGrainReconstruction.html parent grain reconstruction>. The other
% alternatives are developed here.

%% Phase-dependent thresholds
%
% Different phases may require different boundary angles. A cell array gives
% one threshold per phase, in the order of |ebsd.CSList|. Its displayed
% summary makes that order explicit.

ebsd.CSList

%%
% The first entry is |notIndexed|. It is never used as an angular threshold,
% but it must be present. The other four entries belong to the four minerals.
% Here forsterite, the phase that carries the deformation in this specimen,
% is separated at 5 degrees. The other phases keep the 10 degree threshold.

threshold = {10*degree, ...  % notIndexed, never used
  5*degree, ...              % Forsterite
  10*degree, ...             % Enstatite
  10*degree, ...             % Diopside
  10*degree};                % Silicon

grainsPhase = calcGrains(ebsd,'angle',threshold,'minPixel',5);

fprintf('Forsterite grains: uniform 10 degree = %d; phase-dependent = %d\n',...
  length(grainsUniform('Forsterite')),length(grainsPhase('Forsterite')));

%%
% The printed counts show that the lower forsterite threshold splits that
% phase more finely. The other phases use exactly the same criterion as in
% the uniform reconstruction and are unchanged.
%
% An entry may itself be a pair |[highAngle lowAngle]|. The first angle
% separates grains; the second records internal boundaries. See
% <SubGrainBoundaries.html Subgrain Boundaries> for that distinction.

%% Soft thresholds
%
% A hard threshold is discontinuous in the data. Neighbouring pixels 9.9
% degrees apart remain together, while pixels 10.1 degrees apart separate,
% although the physical distinction is unlikely to be that sharp.
%
% <gbcSoft.html |gbcSoft|> replaces the step with an error function. Its two
% parameters are the centre angle and transition width. Connectivity then
% decreases gradually across the band.

grainsSoft = calcGrains(ebsd,gbcSoft([10 2]*degree),'minPixel',5);
grainsHard14 = calcGrains(ebsd,'angle',14*degree,'minPixel',5);

softPhaseCounts = accumarray(grainsSoft.phaseId,1,...
  [length(ebsd.CSList),1]);
hardPhaseCounts = accumarray(grainsHard14.phaseId,1,...
  [length(ebsd.CSList),1]);

fprintf('Soft [10 2] and hard 14 degree phase counts agree: %d\n',...
  isequal(softPhaseCounts,hardPhaseCounts));
fprintf('Soft-criterion boundary segments inside grains: %d\n',...
  length(grainsSoft.innerBoundary));

%%
% On its own, the soft criterion still forms grains from positive graph
% connections. The error function reaches numerical zero only after its
% transition has saturated, so this example merely raises the effective
% splitting angle. Its phase counts match a hard 14 degree threshold.
%
% The fractional values still record the transition band. A pair past the
% centre can have a boundary drawn while remaining connected inside its
% grain. Those weights become useful when
% <GrainReconstructionMCL.html Markovian Clustering> replaces connected
% components with a weighted graph clustering.

%% Segmenting by another per-pixel property
%
% <gbcCustom.html |gbcCustom|> separates neighbouring pixels when a supplied
% per-pixel property differs by more than a threshold. The property may be
% numeric, a <vector3d.vector3d.html |vector3d|>, or a
% <quaternion.quaternion.html |quaternion|>. Vectors and quaternions are
% compared by their angle.
%
% The custom criterion compares only that property; it does not add a phase
% check. Subset a multiphase map to one phase, as below, or enforce phase
% separation in a criterion of your own. This keeps the resulting grains
% phase-homogeneous.
%
% Here grains are defined by their c-axis alone. Two forsterite pixels may
% belong to the same grain whenever their c-axes agree, regardless of the
% rotation about that axis.

fo = ebsd('Forsterite');
cAxis = fo.orientations .* Miller(0,0,1,fo.CS);

grainsC = calcGrains(fo,...
  gbcCustom(cAxis,10*degree,'antipodal'),'minPixel',5);
grainsA = calcGrains(fo,'angle',10*degree,'minPixel',5);

fprintf('Full-orientation grains: %d; c-axis grains: %d\n',...
  length(grainsA),length(grainsC));

%%
% The flag |'antipodal'| is passed to <vector3d.angle.html |angle|>. It makes
% the c-axis an axis rather than a direction. Without it, opposite senses of
% the same axis would be treated as different.
%
% Draw the ordinary reconstruction in black and the c-axis reconstruction in
% red. Black segments that remain visible mark boundaries across which the
% c-axes agree but the rotations about them differ.

ipfKey = ipfColorKey(fo.CS);
ipfColor = ipfKey.orientation2color(fo.orientations);

plot(fo,ipfColor,'micronbar','off')
hold on
plot(grainsA.boundary,'linewidth',3,'lineColor','black')
plot(grainsC.boundary,'linewidth',1,'lineColor','red')
hold off

%%
% Only a few black segments remain on this specimen. The printed counts show
% that 59 full-orientation grains become 58 c-axis grains. Such mergers would
% be more common in a material with a strong fibre texture.

%% Writing your own criterion
%
% A custom criterion is a subclass of
% <grainBoundaryCriterion.html |grainBoundaryCriterion|>. Implement the
% protected method |doEvaluate(obj,ebsd,i,j)|. The arrays |i| and |j| list
% neighbouring pixel indices and the output must have the same size.
%
% This example requires both a small misorientation and adequate band
% contrast. The second condition stops a grain from leaking through a chain
% of poorly indexed pixels. The value |minBC = 50| is specific to the data
% and acquisition settings; inspect the band-contrast distribution before
% choosing it.
%
%   classdef gbcAngleAndBC < grainBoundaryCriterion
%
%   properties
%     threshold = 10*degree
%     minBC = 50
%   end
%
%   methods (Access = protected)
%
%     function out = doEvaluate(obj,ebsd,i,j)
%
%       % delegate the misorientation part
%       out = eval(gbcAngle(obj.threshold),ebsd,i,j);
%
%       % veto connections through low band contrast
%       bad = ebsd.bc(i) < obj.minBC | ebsd.bc(j) < obj.minBC;
%       out(bad) = 0;
%
%     end
%   end
%   end
%
% Save the class as |gbcAngleAndBC.m| on the MATLAB search path. It can then
% be passed like any other criterion:
%
%   grains = calcGrains(ebsd,gbcAngleAndBC,'minPixel',5)
%
% The base class also defines |prepare(obj,ebsd)| for subclasses that need
% information from the whole map. At present, |calcGrains| does not call
% this hook automatically. Precompute that information before constructing
% the criterion, or call an overloaded |prepare| explicitly.

%% Grain reconstruction in heavily deformed microstructures
%
% The threshold angle rests on one assumption: that a misorientation between
% two neighbouring pixels means the same thing everywhere on the map. A
% single threshold should then separate "inside a grain" from "across a grain
% boundary". In a heavily deformed material that assumption fails from both
% sides. Inside a grain the lattice is bent. Small neighbour-to-neighbour
% changes can accumulate to tens of degrees across it. Between two grains,
% the misorientation may be below any threshold one would call high angle.
%
% We use an austenitic steel deformed in situ. It was indexed by spherical
% pattern matching rather than by the Hough transform. Its orientation noise
% is about 0.1 degree. This is roughly one order of magnitude below that of a
% typical Hough-indexed map, so the deformation substructure is resolved.

plottingConvention.default('y↓→x');
mtexdata EMSphinx silent

% the deformed austenite
ebsd = ebsd('Iron fcc');

plot(ebsd,'ipfz')

%%
% The colour gradients within the elongated grains show the bent lattice. We
% zoom into a smaller region to see what a threshold makes of it.

region = [40 30 80 60];
ebsd = ebsd(inpolygon(ebsd,region));

plot(ebsd,'ipfz')

%%
% At the usual 10 degree threshold, the reconstruction misses every boundary
% below that angle. The figure shows several such low-angle boundaries with
% no black line on them.

grains = smoothBoundary(calcGrains(ebsd,'angle',10*degree,'minPixel',10));

plot(ebsd,'ipfz')
hold on
plot(grains.boundary,'linewidth',1.5)
hold off

%%
% Lowering the threshold does not solve the problem. Before it reaches all
% the boundary angles of interest, it cuts through the bent lattice inside
% grains. The dense black lines in the next figure follow contours of the
% smooth orientation field rather than physical grain boundaries.

grains = smoothBoundary(calcGrains(ebsd,'angle',0.5*degree,'minPixel',10));

plot(ebsd,'ipfz')
hold on
plot(grains.boundary,'linewidth',1.5)
hold off

%% Fast multiscale clustering
%
% The way out is to stop asking about pixel pairs in isolation. Fast
% multiscale clustering, <gbcFMC.gbcFMC.html |gbcFMC|>, builds a hierarchy of
% progressively coarser pixel aggregates. It fits the lattice gradient within
% each aggregate. It then compares the residual misorientation between
% aggregates with their internal orientation spread. A 1 degree step between
% two uniform aggregates can therefore be a boundary. A comparable step
% explained by bending within one grain is not. FMC has no threshold angle.
%
% The option |'fmc'| selects this criterion. Its value is |cmaha|. This
% controls how sharply an unexpected residual misorientation suppresses the
% coupling between two aggregates. Larger values return more grains.

grains = calcGrains(ebsd,'fmc',0.5,'minPixel',10);
grains = smoothBoundary(grains);

plot(ebsd,'ipfz')
hold on
plot(grains.boundary,'linewidth',1.5)
hold off

%%
% The low-angle boundaries missed by the 10 degree threshold now appear,
% without the dense spurious contours produced by the 0.5 degree threshold.
%
% Raising |cmaha| resolves more of the substructure within those grains,
% including the dislocation cells that carry the deformation.

grains = calcGrains(ebsd,'fmc',1.5,'minPixel',10);
grains = smoothBoundary(grains);

plot(ebsd,'ipfz')
hold on
plot(grains.boundary,'linewidth',1.5)
hold off

%%
% Finally, we apply the same reconstruction to the full map. Unlike a local
% threshold criterion, FMC clusters the entire map at once rather than one
% pixel pair at a time, which is why this takes a few seconds. The
% |'verbose'| flag prints how far the hierarchy coarsened and the scales
% from which the final grains were read.

mtexdata EMSphinx silent
ebsd = ebsd('Iron fcc');

grains = calcGrains(ebsd,'fmc',1.5,'minPixel',10,'verbose');
grains = smoothBoundary(grains);

plot(ebsd,'ipfz')
hold on
plot(grains.boundary)
hold off

%% Choosing a criterion
%
% Use a phase-dependent threshold when the phases deform differently, a
% custom criterion when the physical separator is another per-pixel
% quantity, and fast multiscale clustering when the lattice bends inside the
% grains. In every case, repeat the reconstruction over defensible nearby
% settings before treating a grain count or size distribution as measured.

%% References
%
% * F. Bachmann, R. Hielscher, and H. Schaeben,
% <https://doi.org/10.1016/j.ultramic.2011.08.002 Grain Detection from 2d
% and 3d EBSD Data---Specification of the MTEX Algorithm>,
% _Ultramicroscopy_ 111 (2011), 1720--1733. This paper derives the Voronoi
% reconstruction used by |calcGrains|.
% * C. McMahon, B. Soe, A. Loeb, A. Vemulkar, M. Ferry, and L. Bassman,
% <https://doi.org/10.1016/j.ultramic.2013.04.009 Boundary identification in
% EBSD data with a generalization of fast multiscale clustering>,
% _Ultramicroscopy_ 133 (2013), 16--25. This paper introduces the criterion
% behind |gbcFMC|.
% * R. Hielscher, F. Bartel, and T. B. Britton,
% <https://doi.org/10.1016/j.ultramic.2019.112836 Gazing at crystal balls:
% Electron backscatter diffraction pattern analysis and cross correlation on
% the sphere>, _Ultramicroscopy_ 207 (2019), 112836. This paper describes
% the spherical indexing of the deformed steel map. For a direct precision
% comparison with Hough indexing, see G. Sparks et al., _Ultramicroscopy_
% 222 (2021), 113187,
% <https://doi.org/10.1016/j.ultramic.2020.113187 doi:10.1016/j.ultramic.2020.113187>.

%% Next
%
% <GrainReconstructionMCL.html Markovian Clustering> continues on the same
% steel region and lets the fractional criterion weights influence the
% grouping itself. The boundaries and the internal boundaries a criterion
% draws are developed in <GrainBoundaries.html Grain Boundaries> and
% <SubGrainBoundaries.html Subgrain Boundaries>.

%#ok<*NASGU>
%#ok<*ASGLU>
%#ok<*NOPTS>
