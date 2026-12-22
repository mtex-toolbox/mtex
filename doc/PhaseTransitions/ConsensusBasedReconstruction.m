%% Parent Grain Reconstruction by Consensus
%
% This page reconstructs prior austenite grains from a martensite EBSD map
% with one reconstruction call.
% A *parent grain* is an austenite grain before the transformation, a
% *child grain* one of the martensite grains measured in its place.
% The page uses the data, the child grains and the fitted orientation
% relationship (OR) of
% <MaParentGrainReconstruction.html Parent Austenite Reconstruction>.
% The variant graph, the votes and the merges of that page are replaced by
% <parentGrainReconstructor.calcParentFromConsensus.html
% |calcParentFromConsensus|> and an ordinary grain reconstruction.
%
% The OR allows every child grain a small number of parent orientations.
% Each child grain takes the one that its neighbours agree with.
% Only neighbouring grains are compared, never a grain with a parent grain
% as a whole.
% The parent orientation may therefore turn slowly within a parent grain.

%% Child grains and the orientation relationship
%
% The child grains are segmented at 3 degrees.
% The OR is fitted by
% <parentGrainReconstructor.calcParent2Child.html |calcParent2Child|>,
% starting from Kurdjumov-Sachs.
% <OrientationRelationshipFit.html Fitting the Orientation Relationship>
% explains that fit.

plottingConvention.default('y↑→x');
mtexdata martensite

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child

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
% |calcParentFromConsensus| gives every child grain one of its candidates.
% It chooses them such that the candidates of neighbouring grains agree
% along as much of the boundary length as possible.
% Two parent orientations agree if their misorientation angle is small
% compared with the |tolerance|, 5 degrees by default.
% The closing section gives the model in full.

job.calcParentFromConsensus

plot(job.parentGrains,job.parentGrains.meanOrientation,'figSize','large')

%%
% This is the *transform* step of a parent grain reconstruction: a child
% grain is assigned a parent orientation and changes to the parent phase.
% The summary lists 15,826 of the 15,873 child grains as parent grains.
% The 47 remaining ones have no boundary that agrees with a neighbour and
% cover 0.09% of the map.
% Neighbouring child grains of one parent grain now carry almost the same
% colour, but they are still separate grains.

%% Parent grains
%
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> transfers
% the parent orientations to the pixels of the map.
% The parent grains follow from an ordinary grain reconstruction of that map
% at a threshold of 5 degrees.

parentEBSD = job.calcParentEBSD;
[parentGrains,parentEBSD] = calcGrains(parentEBSD('Iron fcc'),...
  'angle',5*degree);

plot(parentEBSD,parentEBSD.orientations,'figSize','large')
hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%%
% The map holds 255 parent grains.
% No merge step was needed.
% Inside a parent grain the parent orientations of neighbouring child
% grains differ by less than the threshold, so the segmentation joins them.
% At a parent grain boundary they jump.
% The threshold limits the step between neighbouring pixels, not the spread
% across a grain.
% A parent grain whose orientation turns by more than 5 degrees from one
% side to the other stays one grain.
% White pixels carry no parent orientation.

%% The parent field and the variant
%
% The parent orientation a child grain received above is not one of its
% candidates.
% It is the *parent field* at the grain: the mean of the chosen candidates
% around it, taken along the boundaries that agree.
% A single child grain misses the OR by a degree or two, and its candidates
% miss the parent orientation by as much.
% The mean pools this scatter over the neighbourhood.
%
% With the flag |'variant'| every child grain takes its chosen candidate
% itself, as <parentGrainReconstructor.calcParentFromVote.html
% |calcParentFromVote|> does.

jobV = parentGrainReconstructor(ebsd,grains,job.p2c);
jobV.calcParentFromConsensus('variant');

omega = angle(job.parentGrains.meanOrientation,...
  jobV.parentGrains.meanOrientation) ./ degree;
field2variant = quantile(omega,[0.5 0.95])

% a line plot must not reuse the map figure - its axes leaves no room for labels
close all
histogram(omega,'BinMethod','sqrt','EdgeColor','auto')
xlabel('angle between parent field and chosen candidate (degrees)')
ylabel('number of child grains')

%%
% The parent field lies 1.2 degrees from the chosen candidate in the
% median, and within 3 degrees for 95% of the child grains.
% That is the size of the scatter it pools.
%
% The difference shows in the parent grains.
% With the candidates themselves the same segmentation ends in more of them.

variantEBSD = jobV.calcParentEBSD;
variantGrains = calcGrains(variantEBSD('Iron fcc'),'angle',5*degree);

numParentGrains = [length(parentGrains) length(variantGrains)]
numSmallGrains = [nnz(parentGrains.numPixel < 20) ...
  nnz(variantGrains.numPixel < 20)]

%%
% The count rises from 255 to 356, and 92 of the 101 additional grains
% have fewer than 20 pixels.
% Most of them are single child grains whose candidate lies more than 5
% degrees from the parent orientations around them.
% The parent field draws such a grain towards its neighbours.
% The flag |'variant'| keeps it exactly in the OR with its parent
% orientation.

%% Annealing twins
%
% Austenite frequently contains annealing twins.
% A twin is misoriented from its host by 60 degrees about the normal of a
% {111} plane, the misorientation |CSL(3,job.csParent)|.
% Host and twin share that plane, the twin plane.
% Martensite that formed on the twin plane fits host and twin alike.
% Its neighbours have to decide, and to them the boundary between host and
% twin is a disagreement like any parent grain boundary.
% A thin twin lamella is then easily taken for a part of its host.
%
% The option |'twin'| names the twin misorientation.
% A boundary between a candidate and the twin of the candidate next to it
% then agrees as well, by a quarter.
% It does so only where it runs along the trace of the twin plane, as a
% coherent twin boundary does.

jobT = parentGrainReconstructor(ebsd,grains,job.p2c);
jobT.calcParentFromConsensus('twin',CSL(3,job.csParent));

twinEBSD = jobT.calcParentEBSD;
[twinGrains,twinEBSD] = calcGrains(twinEBSD('Iron fcc'),...
  'angle',5*degree);

gB = twinGrains.boundary('Iron fcc','Iron fcc');
isTwin = angle(gB.misorientation,CSL(3,job.csParent)) < 5*degree;

plot(twinEBSD,twinEBSD.orientations,'figSize','large')
hold on
plot(gB(~isTwin),'lineWidth',2)
plot(gB(isTwin),'lineWidth',2,'lineColor','w')
hold off

numParentGrainsTwin = length(twinGrains)
twinBoundaryShare = sum(gB(isTwin).segLength) ./ sum(gB.segLength)

%%
% The white boundaries are twin boundaries, the black ones general parent
% grain boundaries.
% Several parent grains now contain thin lamellae with straight white
% boundaries on both sides.
% In the map of the previous section most of them are part of their host.
% The count rises from 255 to 280 parent grains, and 30% of the boundary
% length between parent grains is a twin boundary.
% The option costs run time: every candidate is also compared with the four
% twins of the candidates around it.

%% Host or twin pixel by pixel
%
% A child grain takes its parent orientation as a whole.
% A twin boundary of the parent can then only run along the boundaries of
% child grains.
% Martensite on the twin plane fits host and twin alike, however, and the
% segmentation may join it across a twin boundary into one child grain.
% With the flag |'pixel'| every pixel chooses between the parent
% orientation of its grain and the twins of that orientation.
% A pixel pays for the misfit of its own orientation to the parent
% orientation it takes.
% A boundary between host and twin pays for its length, and little where it
% runs along the trace of the twin plane, inside a child grain as well.
% The flag needs the option |'twin'| and a map on a square or hexagonal
% grid.

jobP = parentGrainReconstructor(ebsd,grains,job.p2c);
jobP.calcParentFromConsensus('twin',CSL(3,job.csParent),'pixel');

pixelEBSD = jobP.calcParentEBSD;
grainEBSD = jobT.calcParentEBSD;

%%
% The grains of the job are not changed by the pixel step: |jobP.grains|
% carry the same parent orientations as |jobT.grains|.
% The result of the step is the map returned by |calcParentEBSD|, which
% holds the parent orientation of every pixel.
% The following lines show both maps in a window of 90 by 60 micrometres.

region = [250 5 90 60];
inGrain = grainEBSD(inpolygon(grainEBSD,region));
inPixel = pixelEBSD(inpolygon(pixelEBSD,region));

newMtexFigure('layout',[1 2],'figSize','huge');
plot(inGrain('Iron fcc'),inGrain('Iron fcc').orientations)
mtexTitle('by child grain')

nextAxis
plot(inPixel('Iron fcc'),inPixel('Iron fcc').orientations)
mtexTitle('by pixel')

%%
% The window shows a parent grain with two twin lamellae, the light bands.
% By child grain the edges of the lamellae are ragged, since they follow
% the boundaries of the child grains.
% By pixel they are straight and parallel: the twin boundaries run along
% the trace of the twin plane and cut through child grains.

moved = angle(grainEBSD('Iron fcc').orientations,...
  pixelEBSD('Iron fcc').orientations) > 5*degree;
movedShare = nnz(moved) ./ numel(moved)

%%
% The pixel step changed the parent orientation of 2.4% of the pixels, from
% a host to its twin or back.
% It helps most on a map with retained austenite.
% A retained grain keeps its measured orientation, and the pixels of the
% child grains next to it choose host or twin against that orientation.
% On a map without retained austenite, as this one, the step changes
% little and is not always a gain.
% It also takes nearly as long as the reconstruction with the twin itself.
% The pixel step is therefore an option.
% A misfit below 2 degrees costs a pixel nothing, and the option |'scale'|
% multiplies this bound.
%
% With the additional flag |'shortest'| the misfit only decides which
% orientations a pixel may take.
% These are the host and the twins that lie within 5 degrees of a candidate
% of its child grain and that the grain or one of its neighbours already
% carries.
% Among them the step makes the twin boundaries as short as possible, again
% cheap along the trace.
% It tends to remove small twins that the flag |'pixel'| alone lets grow.

%% How well the neighbours agree
%
% |job.grains.prop.agreement| is the share of the boundary of a grain along
% which the neighbours agree with its parent orientation.
% It is 1 for a grain whose neighbours all chose the same parent
% orientation, and 0 for a grain that stayed a child grain.

plot(job.grains,job.grains.prop.agreement,'figSize','large')
mtexColorbar('title','agreement')
hold on
plot(parentGrains.boundary,'lineWidth',2,'lineColor','w')
hold off

medianAgreement = median(job.grains.prop.agreement,'omitnan')

%%
% White lines are the parent grain boundaries of the default reconstruction.
% Inside the parent grains the agreement is high, 0.79 in the median.
% It is low for the child grains along a parent grain boundary, since part
% of their boundary faces another parent grain.
% A low value therefore says that the neighbourhood is divided, not that the
% choice is wrong.
% The option |'minAgreement'| leaves child grains at or below a given
% agreement untransformed.

%% The tolerance
%
% The |tolerance| is the one parameter that may need adjusting.
% It is the misorientation angle up to which two parent orientations count
% as agreeing, with a smooth transition.
% It has to cover the scatter between neighbouring child grains of one
% parent grain.
% The job summary at the top of the page lists that scatter as |c2c fit|:
% 80% of the boundaries between child grains fit the OR within 2.8 degrees.
% The following loop repeats the reconstruction at three tolerances.

tol = [3 5 7] * degree;
numGrains = zeros(size(tol)); agreement = zeros(size(tol));
for k = 1:length(tol)

  jobS = parentGrainReconstructor(ebsd,grains,job.p2c);
  jobS.calcParentFromConsensus('tolerance',tol(k));
  agreement(k) = median(jobS.grains.prop.agreement,'omitnan');

  ebsdS = jobS.calcParentEBSD;
  numGrains(k) = length(calcGrains(ebsdS('Iron fcc'),'angle',5*degree));

end

agreement
numGrains

%%
% At 3 degrees the tolerance is of the size of the scatter.
% The median agreement drops to 0.59 and the map breaks into 298 parent
% grains.
% At 5 and at 7 degrees the result is almost the same, 255 and 259 parent
% grains.
% A tolerance far above the scatter blurs the difference between the
% candidates of a grain, which lie as close as 3.4 and 10.3 degrees for
% this OR.

%% Comparison with the variant graph
%
% <MaParentGrainReconstruction.html Parent Austenite Reconstruction>
% reaches the parent grains through a variant graph, its clustering, two
% rounds of votes and two merges.
% The following lines run that sequence on the same child grains with the
% same OR.

tic
jobG = parentGrainReconstructor(ebsd,grains,job.p2c);
jobG.calcVariantGraph('threshold',3.5*degree,'tolerance',3.5*degree);
jobG.clusterVariantGraph('includeSimilar');
jobG.calcParentFromVote('minProb',0.5);
jobG.calcGBVotes('p2c','reconsiderAll','threshold',4*degree,...
  'tolerance',1.5*degree);
jobG.calcParentFromVote;
jobG.mergeSimilar('threshold',7.5*degree);
jobG.mergeInclusions('maxSize',50);
graphEBSD = jobG.calcParentEBSD;
timeGraph = toc;

%%
% The consensus is timed in the same way, from the child grains to the
% parent grains and the parent EBSD map.

tic
jobC = parentGrainReconstructor(ebsd,grains,job.p2c);
jobC.calcParentFromConsensus;
consensusEBSD = jobC.calcParentEBSD;
[consensusGrains,consensusEBSD] = calcGrains(...
  consensusEBSD('Iron fcc'),'angle',5*degree);
timeConsensus = toc;

runTime = [timeConsensus timeGraph]
numParentGrains = [length(consensusGrains) length(jobG.parentGrains)]
medianFit = [median(consensusEBSD.fit(:),'omitnan') ...
  median(graphEBSD.fit(:),'omitnan')] ./ degree

%%
% The first entry of each line belongs to the consensus, the second to the
% variant graph.
% |medianFit| is the median angle between the parent orientation
% reconstructed from a single pixel and the one assigned to its grain.

newMtexFigure('layout',[1 2],'figSize','huge');
plot(consensusEBSD,consensusEBSD.orientations)
hold on
plot(consensusGrains.boundary,'lineWidth',1.5)
hold off
mtexTitle('consensus')

nextAxis
plot(graphEBSD('Iron fcc'),graphEBSD('Iron fcc').orientations)
hold on
plot(jobG.parentGrains.boundary,'lineWidth',1.5)
hold off
mtexTitle('variant graph')

%%
% Both routes find the same large parent grains.
% The consensus ends with 255 parent grains and a median fit of 1.6
% degrees, the variant graph with 270 and 1.8 degrees.
% The consensus takes less than half of the time.
% The maps differ in thin lamellae and in small grains along the parent
% grain boundaries.

%% Another orientation relationship
%
% The method does not depend on the phases.
% In the titanium map of <TiBetaReconstruction.html Parent Beta
% Reconstruction> the Burgers OR leaves every alpha grain six candidate beta
% orientations.
% The map also holds a little retained beta.
% A grain of the parent phase takes part with its measured orientation as
% its only candidate.

mtexdata alphaBetaTitanium
[grains,ebsd] = calcGrains(ebsd,'threshold',1.5*degree);

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.Burgers(job.csParent,job.csChild);
job.calcParentFromConsensus;

parentEBSD = job.calcParentEBSD;
[parentGrains,parentEBSD] = calcGrains(parentEBSD('Ti (beta)'),...
  'angle',5*degree);

ipfKey = ipfColorKey(job.csParent);
ipfKey.ipfDirection = vector3d.Y;

plot(parentEBSD,ipfKey.orientation2color(parentEBSD.orientations),...
  'figSize','large')
hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

numLargeGrains = nnz(parentGrains.numPixel >= 1000)

%%
% The 45,606 alpha grains end in 16 large beta grains, which hold 99% of
% the reconstructed area.
% The black dots are beta grains of a few pixels.
% Two thirds of them are retained beta whose measured orientation differs
% from the reconstruction around it.

%% The model behind the consensus
%
% Let $P_i$ be the candidate chosen for the child grain $i$.
% The choice makes the energy
%
% $$E = \sum_{i \sim j} \ell_{ij} \left(1 -
% \exp\left(-\frac{\omega(P_i,P_j)^2}{\sigma^2}\right)\right)$$
%
% small.
% The sum runs over all pairs of neighbouring grains, $\ell_{ij}$ is the
% length of their common boundary, $\omega(P_i,P_j)$ the misorientation
% angle of their parent orientations and $\sigma$ the tolerance.
% A boundary with an angle far below $\sigma$ costs by the square of the
% angle.
% A boundary far above $\sigma$ costs its length, whatever the angle.
% The energy contains no orientation of a parent grain and no assignment of
% child grains to parent grains.
% With the option |'twin'| a boundary between a parent orientation and its
% twin costs three quarters of its length where it runs along the trace of
% the twin plane.
%
% The energy is minimised by mean field annealing.
% Every candidate $u$ of a grain $i$ carries a weight $q_i(u)$, equal for
% all candidates at the start.
% In each step the weight becomes proportional to $\exp(\beta s_i(u))$.
% The support $s_i(u)$ is the share of the boundary of the grain along which
% the candidates of the neighbours agree with $u$, counted by their weights.
% The factor $\beta$ rises from 1/2 to 64, so the weights sharpen until one
% candidate per grain is left.
%
% The support reaches beyond the neighbours.
% It follows chains of agreeing candidates over two further grains, so a
% candidate of a neighbour counts for more if its own neighbours support it.
% The chains decide where the neighbours alone are tied, as for martensite
% that fits a parent grain and its twin alike.
% The options |'depth'| and |'chain'| set the length and the weight of the
% chains.
%
% The parent field $u_i$ is the normalised sum of $0.1 \, L_i P_i$ and of
% $\ell_{ij} \exp(-\omega(P_i,P_j)^2 / \sigma^2) \, u_j$ over the
% neighbours $j$, with $L_i$ the boundary length of the grain.
% It is iterated ten times, and retained parent grains keep their
% orientation.
%
% With the flag |'pixel'|, neighbouring grains whose parent orientations
% agree or are twins of one host orientation form a region.
% Every pixel $p$ of a region takes a member $x_p$, the host or one of its
% twins, such that
%
% $$E_{\mathrm{px}} = \sum_p u_p(x_p) + \sum_{p \sim q} w_{pq} V(x_p,x_q)$$
%
% is small.
% The cost $u_p$ is zero up to a misfit of 2 degrees between the pixel and
% the member and grows with the square of the excess.
% The second sum prices the boundary between host and twin.
% Along the trace of the twin plane it costs an eighth of what it costs
% across the trace.
% It is zero between two grains whose hosts differ by more than $\sigma$.
% With the flag |'shortest'| the cost $u_p$ is zero for the members a pixel
% may take and prohibitive for all others.
% This is the pixel step of
% <parentGrainReconstructor.calcParentFromEnergy.html
% |calcParentFromEnergy|>, minimised by expansion moves.
% <MaParentGrainReconstruction2.html Parent Austenite Reconstruction with
% Twins> describes it on the same map.

%% References
%
% * R. Hielscher, T. Nyyssönen, F. Niessen, and A. A. Gazder,
% <https://doi.org/10.1016/j.mtla.2022.101399 The variant graph approach to
% improved parent grain reconstruction>, _Materialia_ 22 (2022), 101399,
% introduces the candidates of the child grains as the unknowns of the
% reconstruction and gives the variant graph this page compares with.
% * C. Peterson and B. Söderberg,
% <https://doi.org/10.1142/S0129065789000414 A new method for mapping
% optimization problems onto neural networks>, _International Journal of
% Neural Systems_ 1 (1989), 3-22, gives mean field annealing for a choice
% among several states per node, the minimisation used here.
% * Y. Boykov, O. Veksler, and R. Zabih,
% <https://doi.org/10.1109/34.969114 Fast approximate energy minimization
% via graph cuts>, _IEEE Transactions on Pattern Analysis and Machine
% Intelligence_ 23 (2001), 1222-1239, gives the expansion moves that
% minimise the pixel step.
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction
% from partially or fully transformed microstructures in MTEX>, _Journal
% of Applied Crystallography_ 55 (2022), 180-194, defines the
% |parentGrainReconstructor| class and the transform and merge steps.
% * T. Nyyssönen, M. Isakov, P. Peura, and V.-T. Kuokkala,
% <https://doi.org/10.1007/s11661-016-3462-2 Iterative determination of the
% orientation relationship between austenite and martensite from a large
% amount of grain pair misorientations>, _Metallurgical and Materials
% Transactions A_ 47 (2016), 2587-2590, gives the OR-fitting method.

%% Next
%
% Continue with <GrainGraphBasedReconstruction.html Grain Graph Based
% Reconstruction>.
% It decides for whole groups of child grains at once, with a graph that
% has one node per grain.
