%% Martensite Parent Grain Reconstruction
%
% On cooling, every austenite grain of a steel transforms into many
% martensite grains.
% This page recovers the austenite grains from an EBSD map of the
% martensite.
% The austenite grains are the *parent grains*, the martensite grains
% measured in their place the *child grains*.
%
% The orientation relationship (OR) between the two phases leaves every
% child grain a small number of possible parent orientations, its
% *candidates*.
% Child grains of one parent grain have a candidate in common.
% The reconstruction uses this in four steps:
%
% # fit the OR to the map,
% # give every child grain the candidate its neighbours agree with,
% # separate the annealing twins of the austenite pixel by pixel,
% # merge the grains that share a parent orientation and remove the noise.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Segment the measured martensite
%
% A threshold of 3 degrees separates the child grains.
% Many boundaries between neighbouring martensite grains stop short of
% another boundary, so the two grains stay connected around the open end.
% The option |'closeInnerBoundary'| closes such gaps, see
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures>.
% The outlines are smoothed because the reconstruction uses the length and
% the direction of the boundaries.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');
grains = smoothBoundary(grains);

plot(ebsd('Iron bcc'),'ipfz','figSize','large')
hold on
plot(grains.boundary)
hold off

%%
% The former austenite grains already show as regions with their own set of
% colours.
% The reconstruction has to decide which neighbouring child grains belong
% to the same region.

%% Set up the reconstruction job
%
% A <parentGrainReconstructor.parentGrainReconstructor.html
% |parentGrainReconstructor|> holds the measured map, the child grains and
% the current state of the reconstruction.
% It needs an initial guess of the OR, here the one of Kurdjumov and Sachs
% (KS).

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild)

%%
% The summary lists the number and the area of the parent and child grains,
% and how well the boundaries between child grains fit the OR.

%% Fit the orientation relationship
%
% The transformation of a real steel does not follow an ideal OR exactly, so
% the OR has to be fitted to every sample.
% <parentGrainReconstructor.calcParent2Child.html |calcParent2Child|> starts
% from the initial guess and fits the misorientations between neighbouring
% child grains.
% <parentGrainReconstructor.calcGBFit.html |calcGBFit|> returns the misfit
% of every pair of neighbouring child grains, the angle by which their
% misorientation misses the OR.

initialFit = job.calcGBFit ./ degree;

% a line plot must not reuse the map figure - its axes leave no room for labels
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
% The fit moves the histogram to clearly smaller angles.
% The tail that remains comes from pairs of child grains with different
% parents, which no OR can fit.
% <OrientationRelationshipFit.html Fitting the Orientation Relationship>
% explains the method.

%% Map the boundary misfit
%
% <grainBoundary.selectByGrainId.html |selectByGrainId|> finds the boundary
% segments of every pair, so the misfit can be drawn into the map.
% A line is the more opaque the larger the misfit.

[fit,c2cPairs] = job.calcGBFit;
[gB,pairId] = job.grains.boundary.selectByGrainId(c2cPairs);

plot(ebsd('Iron bcc'),'ipfz','figSize','large','faceAlpha',0.5)
hold on
plot(gB,'edgeAlpha',(fit(pairId)./degree-2.5)./2,...
  'lineWidth',2)
hold off

%%
% The opaque lines trace the outlines of the former austenite grains.
% Annealing twins hardly show, since the child grains on both sides of a
% twin boundary mostly fit the OR as well.
% The small dots inside the grains are child grains that fit none of their
% neighbours.
% They crowd in the lower left corner.

%% Choose the parent orientations
%
% <parentGrainReconstructor.calcParentFromNeighborEnergy.html
% |calcParentFromNeighborEnergy|> gives every child grain one of its
% candidates.
% It chooses them such that neighbouring grains agree along as much of the
% boundary length as possible.
%
% Austenite frequently contains annealing twins.
% A twin is misoriented from its host by 60 degrees about the normal of a
% {111} plane, the misorientation |CSL(3,job.csParent)|.
% Host and twin share that plane, the twin plane, and martensite that formed
% on it fits both alike.
% With the option |'twin'| a boundary between host and twin counts as
% partial agreement where it runs along the trace of the twin plane, as a
% coherent twin boundary does.

job.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent))

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The child grains now carry parent orientations.
% Neighbours from one parent grain have almost the same colour, but they are
% still separate grains.
% The few white grains agree with none of their neighbours and stay child
% grains.

%% Separate host and twin pixel by pixel
%
% So far a twin boundary can only run along the outlines of child grains.
% The segmentation may, however, have joined martensite on both sides of it
% into one child grain.
% <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|> therefore
% lets every pixel choose between the parent orientation of its grain and
% the twins of that orientation.
% It weighs how well a pixel fits against the length of the twin boundary,
% which is cheap along the trace of the twin plane.
% A child grain that holds both host and twin is cut into pieces.
%
% The step draws all outlines anew from the pixels, so it takes the option
% |'alpha'| of the segmentation.

job.calcTwinPixels('alpha',12);

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The twin lamellae now have nearly straight and parallel sides that cut
% through child grains.
% Lamellae appear that the child grains had hidden, such as the thin light
% one in the upper left.

%% Merge the parent grains
%
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> merges
% neighbouring grains whose parent orientations differ by less than the
% |threshold|.
% The threshold has to be small, since small grains between two parent
% grains can link them in several steps.
% At 5 degrees it would join parent grains of this map that are clearly
% different.
%
% A badly measured child grain gets a parent orientation as well, but one
% that hardly any other child grain shares.
% After the merge it is left as a tiny parent grain.
% Many of them line up along a scratch in the lower left corner.
% The option |'minPixel'| removes all parent grains of fewer than 25 pixels.
% The parent grains around them grow over their pixels, and |'alpha'| is the
% distance in pixels they may grow from each side.

job.mergeSimilar('threshold',2.5*degree,'minPixel',25,'alpha',12);

%% The parent grains
%
% The outlines follow single pixels and child grains, which makes them
% ragged.
% <grain2d.reduceBoundary.html |reduceBoundary|> keeps every third vertex,
% and <grain2d.smoothBoundary.html |smoothBoundary|> smooths what is left.
% The boundaries whose misorientation is close to a twin are drawn in white.

parentGrains = smoothBoundary(reduceBoundary(job.parentGrains,3));
numParentGrains = length(parentGrains)

gB = parentGrains.boundary('Iron fcc','Iron fcc');
ori = parentGrains('id',gB.grainId).meanOrientation;
isTwin = angle(inv(ori(:,1)) .* ori(:,2),CSL(3,job.csParent)) < 5*degree;
twinBoundaryShare = sum(gB(isTwin).segLength) ./ sum(gB.segLength)

plot(parentGrains,'ipfz','figSize','large','micronbar','off')
hold on
plot(parentGrains.boundary,'lineWidth',3)
plot(gB(isTwin),'lineWidth',2,'lineColor','w')
hold off

%%
% Almost a third of the boundary length between the parent grains belongs to
% twins.
% In the lower left corner the parent grains continue across the scratch.

%% Identify variants and packets
%
% Once the parent orientations are known,
% <parentGrainReconstructor.calcVariants.html |calcVariants|> determines for
% every child grain which of the crystallographically equivalent children of
% its parent it is.
% The number of this *variant* is the |variantId|.
% A *packet* groups the variants that share a {111} plane of the parent, and
% |packetId| tells the packets apart.

job.calcVariants

color = ind2color(job.transformedGrains.packetId);
plot(job.transformedGrains,color,'faceAlpha',0.5,'figSize','large')

hold on
plot(parentGrains.boundary,'lineWidth',3)

grainSelected = parentGrains(parentGrains.findByLocation([100,80]));
plot(grainSelected.boundary,'lineWidth',3,'lineColor','w')
hold off

%%
% Child grains of one packet have the same colour within a parent grain and
% form blocks of parallel laths.
% The white outline selects one parent grain for a closer look.

%% Check a single parent grain
%
% |job.mergeId| holds for every child grain the id of its parent grain, and
% |job.grainsPrior| the child grains themselves.
% Together they give all orientations measured inside the selected grain.
% <calcVariantId.html |calcVariantId|> assigns each of them to a variant and
% a packet of the reconstructed parent orientation.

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
% The coloured points are the measured orientations, the open circles the
% variants predicted from the parent orientation, and the white squares the
% parent orientation itself.
% The measurements gather around the predicted variants, so a single parent
% orientation explains the whole grain.

%% Check the fit of every pixel
%
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> transfers
% the reconstruction back to the pixels of the map.
% Every pixel gets the mean orientation of its parent grain.
% |parentEBSD.fit| is the angle between the measured orientation and the
% nearest variant of that parent orientation.

parentEBSD = job.calcParentEBSD;

plot(parentEBSD,parentEBSD.fit./degree,'figSize','large')
mtexColorbar('title','fit (degrees)')
setColorRange([0,5])
mtexColorMap('LaboTeX')

hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%%
% A parent grain with a wrong orientation would stand out as a dark area.
% Here the dark pixels form only small patches inside the grains.
% The white band in the lower left corner is the scratch, whose pixels have
% no fit.

%% The parent orientation map
%
% The notIndexed pixels inside a parent grain get its orientation as well,
% but no fit.

plot(parentEBSD('Iron fcc'),'ipfz','figSize','large')
hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%%
% The map is filled inside every parent grain.
% Blank pixels remain on the outlines, where a notIndexed pixel belongs to
% neither side.

%% References
%
% * R. Hielscher, <https://arxiv.org/abs/2612.43864 Parent grain
% reconstruction by energy minimisation>, _arXiv_ (2026), introduces the
% neighbour energy and the pixel step used here and compares them with the
% variant graph on 249 maps with a known reference.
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
% <TiBetaReconstruction.html Parent Beta Reconstruction> applies the same
% steps to a titanium alloy.
% <MaParentGrainReconstructionAdvanced.html Options of the Neighbour
% Energy> discusses the options of |calcParentFromNeighborEnergy| and
% |calcTwinPixels|, the tolerance among them, and the model behind the
% method.
