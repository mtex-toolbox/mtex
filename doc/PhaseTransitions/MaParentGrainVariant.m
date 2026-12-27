%% Parent Grain Reconstruction by the Variant Graph
%
% This page reconstructs prior austenite grains from a martensite EBSD map
% through the variant graph.
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% chooses the parent orientations of all child grains in one call, from the
% agreement of neighbouring grains.
% The variant graph instead scores the candidate parent orientations of
% every child grain by how well they fit the candidates of its neighbours.
% The worked sequence has four stages: choose parent variants for the
% confident child grains, reconsider the uncertain ones, merge compatible
% grains, and transfer the result back to the pixel map.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Segment the measured martensite and fit the OR
%
% The child grains and the fitted orientation relationship (OR) are those of
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child

%% Map the boundary misfit
%
% <parentGrainReconstructor.calcGBFit.html |calcGBFit|> returns the misfit
% of every pair of neighbouring child grains to the OR.
% <grainBoundary.selectByGrainId.html |selectByGrainId|> selects all boundary
% segments belonging to those pairs.

[fit,c2cPairs] = job.calcGBFit;
[gB,pairId] = job.grains.boundary.selectByGrainId(c2cPairs);

plot(ebsd('Iron bcc'),'ipfz','figSize','large','faceAlpha',0.5)
hold on
plot(gB,'edgeAlpha',(fit(pairId)./degree-2.5)./2,...
  'lineWidth',2)
hold off

%%
% Transparency converts the angular fit to a boundary diagnostic.
% Opaque segments have larger misfit, while faint segments better match the
% fitted OR. Spatial clusters of opaque segments deserve scrutiny before the
% reconstruction parameters are relaxed.

%% Build the variant graph
%
% A *variant* is one crystallographically equivalent child orientation
% predicted from a single parent orientation through the known OR.
% A *variant graph* has one node per child-grain and candidate-variant pair.
% Edges connect compatible candidates belonging to neighbouring grains.
%
% <parentGrainReconstructor.calcVariantGraph.html |calcVariantGraph|>
% converts angular misfit into an edge weight.
% The |threshold| is the misfit whose weight is one half.
% The |tolerance| controls the width of the transition from high to low
% weight.

job.calcVariantGraph('threshold',3.5*degree,...
  'tolerance',3.5*degree)

%%
% Large maps can reduce the first graph by grouping similarly oriented
% variants, then separate them in a second pass:
%
%   job.calcVariantGraph('threshold',2.5*degree,...
%     'tolerance',2.5*degree,'mergeSimilar')
%   job.clusterVariantGraph
%   job.calcVariantGraph('threshold',2.5*degree,...
%     'tolerance',2.5*degree)
%
% This two-pass route trades variant resolution in the first graph for lower
% cost. The present map is small enough to retain every variant immediately.

%% Cluster candidate variants
%
% <parentGrainReconstructor.clusterVariantGraph.html
% |clusterVariantGraph|> propagates compatibility through the graph.
% The |includeSimilar| option lets candidates within 5 degrees share support.

job.clusterVariantGraph('includeSimilar')

%%
% The result is the table |job.votes|.
% Row |i| of |job.votes.prob| ranks the candidate probabilities for grain |i|.
% The matching entries in |job.votes.parentId| identify those candidates.
% The first column is the best-supported candidate.

plot(job.grains,job.votes.prob(:,1),'figSize','large')
mtexColorbar

%%
% Large uniform values mark grains with a clear parent assignment.
% Values near 0.5 indicate at least two similarly plausible parents.
% Such ambiguity often occurs when the candidates are related by twinning.

%% Transform the confident child grains
%
% *Transform* is the first parent grain reconstruction step.
% Each selected child grain receives one candidate parent orientation and
% changes from the child phase to the parent phase.
% Here only best candidates with probability above 0.5 are accepted.

job.calcParentFromVote('minProb',0.5)

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The map contains transformed parent fragments rather than final parent
% grain footprints. The strict vote transforms 15,797 child grains,
% leaving 75 child grains that occupy 0.6% of the indexed area.
% A manual alternative is
% <parentGrainReconstructor.selectInteractive.html |selectInteractive|>:
%
%   job.selectInteractive
%
% It lets a reader click a grain and choose among its candidate parents.
% It is not executed here because a published page must run without clicks.

%% Reconsider uncertain grains from their neighbours
%
% A second variant-graph pass with relaxed probabilities is one route.
% Here <parentGrainReconstructor.calcGBVotes.html |calcGBVotes|> instead asks
% the already reconstructed neighbours to vote for potential parents.
% |reconsiderAll| also permits an earlier assignment to be replaced.
% Grains switch to their best fitting parent in rounds of non-neighbouring
% grains, until no grain can shorten the boundary to disagreeing neighbours.

job.calcGBVotes('p2c','reconsiderAll','threshold',4*degree,...
  'tolerance',1.5*degree)

job.calcParentFromVote

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The new parent fragments fill much of the space left by the strict vote.
% It leaves 42 child grains, occupying 0.054% of the indexed area.

%% Merge compatible parent fragments
%
% *Merge* is the second parent grain reconstruction step.
% Neighbouring transformed grains with compatible parent orientations are
% combined into one parent-grain footprint.
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> combines
% neighbours whose parent orientations differ by less than the |threshold|.
%
% The threshold balances two errors.
% Small fragments can link two parent grains in several steps, so at 7.5
% degrees parent grains merge that differ by more than 9 degrees.
% The parent orientations of the fragments of one parent grain scatter as
% well, so at 3 degrees many small fragments stay separate.

job.mergeSimilar('threshold',4*degree);
job.grains = smoothBoundary(job.grains);

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The similarly coloured fragments have coalesced into larger parent grains.
% Small enclosed child grains still interrupt some of those footprints.

%% Merge small inclusions
%
% An inclusion is a grain entirely enclosed by another grain.
% Some poorly indexed child grains remain as inclusions because no parent
% orientation could be assigned confidently.
% <parentGrainReconstructor.mergeInclusions.html |mergeInclusions|> merges
% inclusions of at most 50 pixels into the surrounding parent grain.

job.mergeInclusions('maxSize',50);

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The large parent-grain shapes remain, while small enclosed fragments no
% longer break them up. This operation changes topology rather than choosing
% another parent variant.

%% Trace a parent back to its children
%
% |job.grainsPrior| preserves the grains before reconstruction.
% For every input grain, |job.mergeId| stores the ID of its current parent.
% Combining them selects all children of one parent grain, here the one at
% the position (100,80).

grainSelected = job.parentGrains(job.parentGrains.findByLocation([100,80]));
childGrains = job.grainsPrior(job.mergeId == grainSelected.id);

plot(childGrains,'ipfz','figSize','large')
hold on
plot(grainSelected.boundary,'lineWidth',2)
hold off

%%
% The child-grain mosaic exactly fills the selected parent outline.
% The grain is looked up by location because its ID depends on the
% details of the reconstruction.

%% Reconstruct the parent EBSD map
%
% The reconstruction so far used grain means.
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> assigns a
% parent orientation to each transformed pixel in the original EBSD map.

parentEBSD = job.calcParentEBSD;

plot(parentEBSD('Iron fcc'),'ipfz','figSize','large')

%%
% The reconstructed pixel colours follow the parent-grain partition.
% Remaining blank pixels were not assigned a parent orientation.
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% goes on from such a map: it classifies the variants and packets and checks
% the fit of every pixel.

%% Comparison with the neighbour energy
%
% The following lines reconstruct the same child grains with the same OR
% by <parentGrainReconstructor.calcParentFromNeighborEnergy.html
% |calcParentFromNeighborEnergy|>, and merge its parent grains at 2.5
% degrees.

jobN = parentGrainReconstructor(ebsd,grains,job.p2c);
jobN.calcParentFromNeighborEnergy;
jobN.mergeSimilar('threshold',2.5*degree);
neighborEBSD = jobN.calcParentEBSD;

numParentGrains = [length(job.parentGrains) length(jobN.parentGrains)]
medianFit = [median(parentEBSD.fit(:),'omitnan') ...
  median(neighborEBSD.fit(:),'omitnan')] ./ degree

%%
% The first entry of each line belongs to the variant graph, the second to
% the neighbour energy.
% |medianFit| is the median angle between the misorientation from the
% parent orientation of a pixel to its child orientation and the nearest
% variant of the OR.

newMtexFigure('layout',[1 2],'figSize','huge');
plot(parentEBSD('Iron fcc'),parentEBSD('Iron fcc').orientations)
hold on
plot(job.parentGrains.boundary,'lineWidth',1.5)
hold off
mtexTitle('variant graph')

nextAxis
plot(neighborEBSD('Iron fcc'),neighborEBSD('Iron fcc').orientations)
hold on
plot(jobN.parentGrains.boundary,'lineWidth',1.5)
hold off
mtexTitle('neighbour energy')

%%
% Both routes find the same large parent grains.
% The variant graph ends with 364 parent grains, the neighbour energy with
% 310, both with a median fit of 1.7 degrees.
% The maps differ in thin lamellae and in small grains along the parent
% grain boundaries.
% The neighbour energy needs no thresholds on probabilities.
% Its parent orientations scatter less within a parent grain, so the merge
% needs a smaller threshold.

%% References
%
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction
% from partially or fully transformed microstructures in MTEX>, _Journal
% of Applied Crystallography_ 55 (2022), 180-194, defines the generic MTEX
% reconstruction framework, the |parentGrainReconstructor| class and the
% transform and merge steps.
% * R. Hielscher, T. Nyyssönen, F. Niessen, and A. A. Gazder,
% <https://doi.org/10.1016/j.mtla.2022.101399 The variant graph approach to
% improved parent grain reconstruction>, _Materialia_ 22 (2022), 101399,
% gives the graph construction and clustering algorithm used here.

%% Next
%
% <TiBetaReconstruction.html Parent Beta Phase Reconstruction> applies the
% variant graph to the beta phase of a titanium alloy.
% <TransformationTexture.html Transformation Texture> uses a
% parent-to-child OR to predict how a parent texture transforms into the
% child variants.
