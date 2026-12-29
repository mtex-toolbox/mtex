%% Parent Grain Reconstruction by the Variant Graph
%
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% chooses the parent orientations of all child grains in one call.
% The *variant graph* makes the same choice in separate steps, by votes.
% Every child grain first gets a list of possible parent orientations with
% probabilities, and becomes a parent grain only where the list is clear.
%
% The reconstruction has four steps:
%
% # score the possible parent orientations of every child grain,
% # transform the child grains with a clear result,
% # let the parent grains found so far vote on all grains,
% # merge the grains that share a parent orientation and remove the noise.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Set up the job and fit the OR
%
% The child grains and the fitted orientation relationship (OR) are those of
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');
grains = smoothBoundary(grains);

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child

%% Build the variant graph
%
% A child orientation may stem from 24 parent orientations through the OR,
% its *candidates*.
% The variant graph has one node for every candidate of every child grain.
% An edge connects two candidates of neighbouring grains that are close to
% each other, so that both grains may come from the same parent grain.
%
% <parentGrainReconstructor.calcVariantGraph.html |calcVariantGraph|>
% computes the weight of an edge from the angle between the two candidates.
% At the |threshold| the weight is one half.
% The |tolerance| is the width of the transition from one to zero.

job.calcVariantGraph('threshold',3.5*degree,...
  'tolerance',3.5*degree)

%%
% The graph of a large map can be computed in two passes.
% The first pass, with the option |'mergeSimilar'|, treats similar
% candidates as one, and the second separates them:
%
%   job.calcVariantGraph('threshold',2.5*degree,...
%     'tolerance',2.5*degree,'mergeSimilar')
%   job.clusterVariantGraph
%   job.calcVariantGraph('threshold',2.5*degree,...
%     'tolerance',2.5*degree)

%% Score the candidates
%
% <parentGrainReconstructor.clusterVariantGraph.html
% |clusterVariantGraph|> passes the support of a candidate on along the
% edges.
% Candidates that agree with many grains around them gain probability, the
% others lose it.
% With the option |'includeSimilar'| candidates within 5 degrees of each
% other share their support.

job.clusterVariantGraph('includeSimilar')

%%
% The result is the table |job.votes| with one row for every child grain.
% |job.votes.prob| lists the probabilities of the candidates, the largest
% first, and |job.votes.parentId| tells which candidates they belong to.
% The map shows the probability of the best candidate.

plot(job.grains,job.votes.prob(:,1),'noBoundary','figSize','large')
mtexColorbar('title','probability of the best candidate')

%%
% For most child grains a single candidate holds almost all of the
% probability.
% A value near 0.5 marks a child grain with two equally good candidates.
% Often these are a parent grain and its annealing twin, which share the
% martensite that formed on the twin plane.

%% Transform the clear child grains
%
% <parentGrainReconstructor.calcParentFromVote.html |calcParentFromVote|>
% gives a child grain the parent orientation of its best candidate and
% changes its phase to austenite.
% With the option |'minProb'| it does so only for probabilities above 0.5.

job.calcParentFromVote('minProb',0.5)

plot(job.parentGrains,'ipfz','figSize','large')

%%
% Neighbours from one parent grain have almost the same colour, but they are
% still separate grains.
% The white gaps are the child grains without a clear result.
%
% <parentGrainReconstructor.selectInteractive.html |selectInteractive|>
% decides such grains by hand: a click on a grain lists its candidates.

%% Let the parent grains vote
%
% Now most child grains have neighbours with a parent orientation.
% <parentGrainReconstructor.calcGBVotes.html |calcGBVotes|> with the option
% |'p2c'| lets these neighbours vote.
% With |'reconsiderAll'| the grains that already have a parent orientation
% are voted on as well.
% A grain changes its parent orientation if this shortens the boundary to
% neighbours that disagree.

job.calcGBVotes('p2c','reconsiderAll','threshold',4*degree,...
  'tolerance',1.5*degree)

job.calcParentFromVote

plot(job.parentGrains,'ipfz','figSize','large')

%%
% The gaps are filled, and single grains of a different colour inside a
% parent grain have taken the colour of their neighbours.

%% Merge the parent grains
%
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> merges
% neighbouring grains whose parent orientations differ by less than the
% |threshold|.
% Every parent orientation comes from a single child grain here, so the
% parent orientations within one parent grain scatter by a few degrees.
% A threshold below this scatter leaves parent grains in pieces.
% With a large threshold small grains link different parent grains.
%
% Badly measured child grains end up as tiny parent grains or stay child
% grains.
% Many of them line up along a scratch in the lower left corner.
% The option |'minPixel'| removes grains of fewer than 25 pixels.
% The parent grains around them grow over their pixels, by at most |'alpha'|
% pixels from each side.

job.mergeSimilar('threshold',4*degree,'minPixel',25,'alpha',12);

%%
% <grain2d.reduceBoundary.html |reduceBoundary|> and
% <grain2d.smoothBoundary.html |smoothBoundary|> smooth the outlines, which
% still follow the single pixels.

parentGrains = smoothBoundary(reduceBoundary(job.parentGrains,3));

plot(parentGrains,'ipfz','figSize','large','micronbar','off')
hold on
plot(parentGrains.boundary,'lineWidth',3)
hold off

%%
% Every austenite grain is one grain now, also across the scratch.
% The boundaries of the twin lamellae remain uneven, since they follow the
% outlines of the child grains.

%% Trace a parent back to its children
%
% |job.grainsPrior| holds the child grains, and |job.mergeId| the id of the
% parent grain of each of them.
% Together they give all child grains of one parent grain, here of the one
% at the position (100,80).

grainSelected = parentGrains(parentGrains.findByLocation([100,80]));
childGrains = job.grainsPrior(job.mergeId == grainSelected.id);

plot(smoothBoundary(childGrains),'ipfz','figSize','large')
hold on
plot(grainSelected.boundary,'lineWidth',3)
hold off

%%
% The child grains form blocks of parallel laths, and only a few colours
% repeat within the grain.
% Each colour belongs to one or a few of the 24 variants that a single
% parent orientation can produce.

%% Comparison with the neighbour energy
%
% <parentGrainReconstructor.calcParentFromNeighborEnergy.html
% |calcParentFromNeighborEnergy|> reconstructs the same child grains with
% the same OR in one call.
% Its parent orientations scatter less, so a smaller merge threshold
% suffices.

jobN = parentGrainReconstructor(ebsd,grains,job.p2c);
jobN.calcParentFromNeighborEnergy;
jobN.mergeSimilar('threshold',2.5*degree,'minPixel',25,'alpha',12);

%%
% The quality of both results is measured by the fit of the pixels, the
% angle between a measured orientation and the nearest variant of its parent
% orientation.
% The first number of each pair belongs to the variant graph.

numParentGrains = [length(job.parentGrains) length(jobN.parentGrains)]

parentEBSD = job.calcParentEBSD; neighborEBSD = jobN.calcParentEBSD;
medianFit = [median(parentEBSD.fit(:),'omitnan') ...
  median(neighborEBSD.fit(:),'omitnan')] ./ degree

%%

neighborGrains = smoothBoundary(reduceBoundary(jobN.parentGrains,3));

newMtexFigure('layout',[1 2],'figSize','huge');
plot(parentGrains,'ipfz','micronbar','off')
mtexTitle('variant graph')

nextAxis
plot(neighborGrains,'ipfz','micronbar','off')
mtexTitle('neighbour energy')

%%
% Both methods find the same large parent grains and fit the pixels equally
% well.
% They differ in thin twin lamellae and in small grains between the large
% ones.
% The neighbour energy needs no thresholds on votes.
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% also shows how it separates the twin lamellae pixel by pixel.

%% References
%
% * R. Hielscher, <https://arxiv.org/abs/2612.43864 Parent grain
% reconstruction by energy minimisation>, _arXiv_ (2026), introduces the
% neighbour energy and compares it with the variant graph on 249 maps with
% a known reference.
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
% <TransformationTexture.html Transformation Texture> uses a
% parent-to-child OR to predict how a parent texture transforms into the
% child variants.
