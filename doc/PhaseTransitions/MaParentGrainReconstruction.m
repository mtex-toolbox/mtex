%% Martensite Parent Grain Reconstruction
%
% This page reconstructs prior austenite grains from a martensite EBSD map.
% A *parent grain* is an austenite grain before the transformation, a
% *child grain* one of the martensite grains measured in its place.
% The orientation relationship (OR) between the two phases allows every
% child grain a small number of parent orientations.
% Each child grain takes the one that its neighbours agree with.
% <parentGrainReconstructor.calcParentFromNeighborEnergy.html
% |calcParentFromNeighborEnergy|> makes this choice for all child grains in
% one call.
% <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|> then
% separates annealing twins of the austenite pixel by pixel.
% Merging the grains that share a parent orientation gives the parent
% grains.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Segment the measured martensite
%
% A grain is a phase-homogeneous, spatially connected region of EBSD pixels
% produced by segmentation. A 3-degree threshold separates the child grains.
% Grains with fewer than two pixels are removed during segmentation.
% Many boundaries between neighbouring martensite grains stop short of
% another boundary, so the two grains stay connected around the open end.
% The option |'closeInnerBoundary'| closes such gaps and separates the
% grains, see <GrainReconstructionDeformed.html Grain Reconstruction in
% Deformed Microstructures>.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');

plot(ebsd('Iron bcc'),'ipfz','figSize','large')
hold on
plot(grains.boundary)
hold off

%%
% The orientation colours form groups inside larger, former austenite
% regions. The black lines show the deliberately fine child-grain partition.
% Reconstruction must decide which neighbouring child grains share a parent.

%% Set up the reconstruction job
%
% A <parentGrainReconstructor.parentGrainReconstructor.html
% |parentGrainReconstructor|> stores the input and the current reconstruction.
% It also records how each measured child grain maps to a recovered parent.

job = parentGrainReconstructor(ebsd,grains);

%%
% The constructor guesses the parent and child phases from their populations.
% Supply an OR as the third constructor argument if that guess is wrong.
% In this fully transformed sample, we instead set the phase symmetries by
% assigning an initial parent-to-child OR after construction.

job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild)

%%
% The displayed summary reports parent and child grain counts, their areas,
% and the fraction of input child grains already transformed.
% It also reports four quintiles of the boundary OR misfit. For the initial
% Kurdjumov-Sachs (KS) guess these are 2.28, 3.26, 4.18, and 5.14 degrees.

%% Fit the parent-to-child orientation relationship
%
% A real austenite-to-martensite transformation does not follow one ideal OR
% exactly. The OR should therefore be fitted for each sample.
% <parentGrainReconstructor.calcParent2Child.html |calcParent2Child|>
% implements the iterative method proposed by Nyyssönen and co-workers.
% It starts from the KS guess and fits the child-to-child misorientations.
% <parentGrainReconstructor.calcGBFit.html |calcGBFit|> returns the misfit of
% every boundary between two child grains to the OR.

initialFit = job.calcGBFit ./ degree;

% a line plot must not reuse the map figure - its axes leaves no room for labels
close all
histogram(initialFit,'BinMethod','sqrt','EdgeColor','auto')
hold on

job.calcParent2Child

optimizedFit = job.calcGBFit ./ degree;
histogram(optimizedFit,'BinMethod','sqrt','EdgeColor','auto')
xlabel('disorientation angle (degrees)')
legend('initial KS OR','fitted OR')
hold off

%%
% The fitted OR is 2 degrees from the ideal Nishiyama-Wassermann OR.
% Its first misfit quintile is 1.1 degrees, against 2.3 degrees for KS, so
% the fitted histogram lies at smaller disorientations.
% The fit assumes that most measured boundaries are child-to-child
% boundaries.
% <OrientationRelationshipFit.html Fitting the Orientation Relationship>
% explains the fit in detail.

%% The candidates of a child grain
%
% A *variant* is one of the crystallographically equivalent child
% orientations predicted from a single parent orientation through the OR.
% Read from the child, the OR leaves 24 parent orientations a child
% orientation may stem from.
% These are the *candidates* of a child grain.

cand = variants(job.p2c,grains(1).meanOrientation,'parent');

plotPDF(cand,Miller(1,0,0,job.csParent),'MarkerSize',6)

candAngle = sort(angle(cand(1),cand(2:end))) ./ degree;
nearestCandidates = candAngle(1:3)

%%
% The pole figure shows the cube axes of the 24 candidates of one child
% grain.
% For the fitted OR they come in pairs: the nearest candidate is 3.4 degrees
% away, the next one 10.3 degrees.
% Exactly one candidate is the parent orientation the grain formed from.
% The child grain alone cannot tell which.
% Its neighbours can: two child grains of one parent grain have a
% candidate in common, up to the scatter of the transformation.

%% Choose the parent orientations
%
% |calcParentFromNeighborEnergy| gives every child grain one of its
% candidates.
% It chooses them such that the candidates of neighbouring grains agree
% along as much of the boundary length as possible.
% Two parent orientations agree if their misorientation angle is small
% compared with the |tolerance|, 5 degrees by default.
%
% Austenite frequently contains annealing twins.
% A twin is misoriented from its host by 60 degrees about the normal of a
% {111} plane, the misorientation |CSL(3,job.csParent)|.
% Host and twin share that plane, the twin plane.
% Martensite that formed on the twin plane fits host and twin alike.
% With the option |'twin'| a boundary between a candidate and the twin of
% the candidate next to it agrees as well, where it runs along the trace of
% the twin plane, as a coherent twin boundary does.

job.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent))

plot(job.parentGrains,'ipfz','figSize','large')

%%
% This is the *transform* step of a parent grain reconstruction: a child
% grain is assigned a parent orientation and changes to the parent phase.
% The summary lists 15,849 of the 15,872 child grains as parent grains.
% The 23 remaining ones have no boundary that agrees with a neighbour and
% cover 0.03% of the map.
% Neighbouring child grains of one parent grain now carry almost the same
% colour, but they are still separate grains.

%% Host or twin pixel by pixel
%
% A child grain takes its parent orientation as a whole, so a twin boundary
% of the parent can only run along the boundaries of child grains.
% The segmentation may, however, join martensite across a twin boundary
% into one child grain.
% |calcTwinPixels| lets every pixel choose between the parent orientation
% of its grain and the twins of that orientation.
% A pixel pays for the misfit of its own orientation to the parent
% orientation it takes.
% A boundary between host and twin pays for its length, and little where it
% runs along the trace of the twin plane, inside a child grain as well.
% A child grain whose pixels take both the host and a twin is cut there.
% Every piece has one parent orientation and is a grain of the job.
% The step needs a reconstruction with the option |'twin'| and a map on a
% square or hexagonal grid.
% It draws the grain outlines anew, so it takes the option |'alpha'| of the
% segmentation above.
%
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> transfers
% the parent orientations to the pixels of the map, before and after the
% step.

grainEBSD = job.calcParentEBSD;
job.calcTwinPixels('alpha',12);
parentEBSD = job.calcParentEBSD;
numGrains = [length(grains) length(job.grains)]

region = [250 5 90 60];
inGrain = grainEBSD(inpolygon(grainEBSD,region));
inPixel = parentEBSD(inpolygon(parentEBSD,region));

newMtexFigure('layout',[1 2],'figSize','huge');
plot(inGrain('Iron fcc'),inGrain('Iron fcc').orientations)
mtexTitle('by child grain')

nextAxis
plot(inPixel('Iron fcc'),inPixel('Iron fcc').orientations)
mtexTitle('by pixel')

%%
% The window of 90 by 60 micrometres shows a parent grain with two twin
% lamellae, the light bands.
% By child grain the edges of the lamellae are ragged, since they follow
% the boundaries of the child grains.
% By pixel they are straight and parallel: the twin boundaries run along
% the trace of the twin plane and cut through child grains.
% The cuts raise the number of child grains from 15,872 to 16,487.

%% Parent grains
%
% Every grain of the job now lies on one side of a twin boundary.
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> merges
% neighbouring grains whose parent orientations differ by less than the
% |threshold|.
% The merged grains are the parent grains.
%
% The threshold has to be small, since small grains between two parent
% grains can link them in several steps.
% At 5 degrees this joins parent grains of this map that differ by more
% than 6 degrees.

job.mergeSimilar('threshold',2.5*degree);

parentGrains = smoothBoundary(job.parentGrains);
numParentGrains = length(parentGrains)

gB = parentGrains.boundary('Iron fcc','Iron fcc');
ori = parentGrains('id',gB.grainId).meanOrientation;
isTwin = angle(inv(ori(:,1)) .* ori(:,2),CSL(3,job.csParent)) < 5*degree;
twinBoundaryShare = sum(gB(isTwin).segLength) ./ sum(gB.segLength)

plot(parentGrains,parentGrains.meanOrientation,'figSize','large')
hold on
plot(parentGrains.boundary,'lineWidth',2)
plot(gB(isTwin),'lineWidth',2,'lineColor','w')
hold off

%%
% The map holds 340 parent grains, 98 of them smaller than 10 pixels.
% White lines are twin boundaries, which make up 31% of the boundary length
% between parent grains; black lines are general parent grain boundaries.
% The white areas are the few child grains without a parent orientation.

%% Identify variants and packets
%
% Once the parent orientations are known,
% <parentGrainReconstructor.calcVariants.html |calcVariants|> classifies each
% transformed child grain. |variantId| is its finest crystallographic class.
% A *packet* groups variants that share the parent {111} habit plane.
% In this reconstruction, |packetId| selects the parent {111} plane closest
% to the martensite (011) plane.

job.calcVariants

color = ind2color(job.transformedGrains.packetId);
plot(job.transformedGrains,color,'faceAlpha',0.5,'figSize','large')

hold on
plot(parentGrains.boundary,'lineWidth',3)

grainSelected = parentGrains(parentGrains.findByLocation([100,80]));
plot(grainSelected.boundary,'lineWidth',3,'lineColor','w')
hold off

%%
% Equal colours identify child grains in the same packet.
% Thick black lines show the parent grain boundaries.
% The white outline selects one parent grain for a closer crystallographic
% check.

%% Check the selected parent's crystallography
%
% <calcVariantId.html |calcVariantId|> independently assigns variant and
% packet IDs to every measured child orientation inside the selected parent.
% |job.mergeId| holds for every child grain the id of its parent grain, and
% |job.grainsPrior| the child grains themselves.

childGrains = job.grainsPrior(job.mergeId == grainSelected.id);
childOri = job.ebsdPrior(childGrains).orientations;
parentOri = grainSelected.meanOrientation;
[variantId,packetId] = calcVariantId(parentOri,childOri,job.p2c);

color = ind2color(packetId);
plotPDF(childOri,color,Miller(0,0,1,childOri.CS),...
  'MarkerSize',2,'markerEdgeColor','none','all')

hold on
plot(parentOri.symmetrise * Miller(0,0,1,parentOri.CS),...
  'markerSize',10,'marker','s','markerFaceColor','w',...
  'markerEdgeColor','k','lineWidth',2)

childVariants = variants(job.p2c,parentOri);
plotPDF(childVariants,'markerFaceColor','none','lineWidth',1.5,...
  'markerEdgeColor','k')
hold off

%%
% Coloured points are measured child orientations, grouped by packet.
% Black open markers are the theoretical variants of the reconstructed parent.
% Their agreement tests the reconstruction inside one grain rather than only
% checking the final boundary shapes.

%% Check the per-pixel reconstruction fit
%
% After the merge |calcParentEBSD| gives every pixel the mean orientation of
% its parent grain.
% |parentEBSD.fit| is the angle between the misorientation from this
% orientation to the measured child orientation of the pixel and the nearest
% variant of the OR.

parentEBSD = job.calcParentEBSD;

plot(parentEBSD,parentEBSD.fit./degree,'figSize','large')
mtexColorbar('title','fit (degrees)')
setColorRange([0,5])
mtexColorMap('LaboTeX')

hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%%
% Low values show pixels consistent with their parent orientation.
% The black boundaries reveal whether larger fits concentrate at parent-grain
% edges or occupy a grain interior.

%% The parent orientation map
%
% |calcParentEBSD| also gives the notIndexed pixels inside a parent grain
% the orientation of this grain, but no fit.

plot(parentEBSD('Iron fcc'),parentEBSD('Iron fcc').orientations,...
  'figSize','large')
hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%%
% The map is filled inside every parent grain.
% Blank pixels remain on the outlines of the parent grains, where a
% notIndexed pixel belongs to neither side, and in the few child grains
% without a parent orientation.

%% References
%
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction
% from partially or fully transformed microstructures in MTEX>, _Journal
% of Applied Crystallography_ 55 (2022), 180-194, defines the generic MTEX
% reconstruction framework and the |parentGrainReconstructor| class.
% * R. Hielscher, T. Nyyssönen, F. Niessen, and A. A. Gazder,
% <https://doi.org/10.1016/j.mtla.2022.101399 The variant graph approach to
% improved parent grain reconstruction>, _Materialia_ 22 (2022), 101399,
% introduces the candidates of the child grains as the unknowns of the
% reconstruction.
% * T. Nyyssönen, M. Isakov, P. Peura, and V.-T. Kuokkala,
% <https://doi.org/10.1007/s11661-016-3462-2 Iterative determination of the
% orientation relationship between austenite and martensite from a large
% amount of grain pair misorientations>, _Metallurgical and Materials
% Transactions A_ 47 (2016), 2587-2590, gives the OR-fitting method.

%% Next
%
% <MaParentGrainReconstructionAdvanced.html Advanced Parent Grain
% Reconstruction> discusses the options of |calcParentFromNeighborEnergy|
% and |calcTwinPixels|, the tolerance among them, and the model behind the
% method.
