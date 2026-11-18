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
% options. It also accepts a criterion object directly, so this call is
% the same as |calcGrains(ebsd,'angle',10*degree,'minPixel',5)|.

grainsUniform = calcGrains(ebsd,gbcAngle(10*degree),'minPixel',5);

%%
% MTEX supplies <gbcAngle.html |gbcAngle|>, <gbcSoft.html |gbcSoft|>,
% <gbcCustom.html |gbcCustom|>, <gbcVariants.html |gbcVariants|>,
% <gbcFMC.gbcFMC.html |gbcFMC|>, and <gbcVariational.html
% |gbcVariational|>. The default is |gbcAngle|.
% The criterion |gbcVariants| separates variant ids during
% <MaParentGrainReconstruction.html parent grain reconstruction>, and
% |gbcFMC| and |gbcVariational| are the subject of
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures>. The other alternatives are developed here.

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

newMtexFigure('layout',[2,1])
plot(ebsd,'micronbar','off'), legend off
hold on
plot(smoothBoundary(grainsUniform).boundary,'linewidth',1)
hold off
mtexTitle('10 degree for every phase')
nextAxis
plot(ebsd,'micronbar','off'), legend off
hold on
plot(smoothBoundary(grainsPhase).boundary,'linewidth',1)
hold off
mtexTitle('5 degree for forsterite')

%%
% The lower threshold adds boundaries inside the blue forsterite grains and
% splits them more finely. The other phases use exactly the same criterion
% as in the uniform reconstruction and are unchanged.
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

grainsSoft = smoothBoundary(calcGrains(ebsd,gbcSoft([10 2]*degree),'minPixel',5));

plot(ebsd,'micronbar','off'), legend off
hold on
plot(grainsSoft.boundary,'linewidth',1)
plot(grainsSoft.innerBoundary,'linewidth',2,'lineColor','red')
hold off

%%
% On its own, the soft criterion still forms grains from positive graph
% connections. The error function reaches numerical zero only after its
% transition has saturated, so this example merely raises the effective
% splitting angle. It returns as many grains of each phase as a hard
% 14 degree threshold.
%
% The fractional values still record the transition band. A pair past the
% centre can have a boundary drawn while remaining connected inside its
% grain; these are the red segments ending inside a grain. Those weights become useful when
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
% Only a few black segments remain on this specimen, so the c-axis joins
% hardly any grains. Such mergers would be more common in a material with a
% strong fibre texture.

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

%% Choosing a criterion
%
% Use a phase-dependent threshold when the phases deform differently, a
% custom criterion when the physical separator is another per-pixel
% quantity, and fast multiscale clustering when the lattice bends inside the
% grains or the variational criterion when the boundaries are smeared over
% several pixels, as in <GrainReconstructionDeformed.html Grain
% Reconstruction in Deformed Microstructures>. In every case, repeat the reconstruction over
% defensible nearby settings before treating a grain count or size
% distribution as measured.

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

%% Next
%
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures> applies the threshold and fast multiscale clustering to a
% heavily deformed steel. <GrainReconstructionMCL.html Markovian Clustering>
% lets the fractional weights of a soft criterion influence the grouping
% itself. The boundaries and the internal boundaries a criterion draws are
% developed in <GrainBoundaries.html Grain Boundaries> and
% <SubGrainBoundaries.html Subgrain Boundaries>.

%#ok<*NASGU>
%#ok<*ASGLU>
%#ok<*NOPTS>
