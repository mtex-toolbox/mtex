%% Advanced Parent Grain Reconstruction
%
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% reconstructs prior austenite grains with
% <parentGrainReconstructor.calcParentFromNeighborEnergy.html
% |calcParentFromNeighborEnergy|> at its defaults.
% This page discusses the options of that method on the same map: the
% parent field and the variant, annealing twins of the austenite, a choice
% between host and twin pixel by pixel, the agreement of the neighbours and
% the tolerance.
% It closes with the model behind the method.

%% The default reconstruction
%
% The child grains, the fitted orientation relationship (OR) and the
% reconstruction at the defaults are those of the previous page.
% Every option below is compared with them.

plottingConvention.default('y↑→x');
mtexdata martensite

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child;
job.calcParentFromNeighborEnergy;

parentEBSD = job.calcParentEBSD;
[parentGrains,parentEBSD] = calcGrains(parentEBSD('Iron fcc'),...
  'angle',5*degree);

plot(parentEBSD,parentEBSD.orientations,'figSize','large')
hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%% The parent field and the variant
%
% The parent orientation a child grain receives is not one of its
% candidates, the 24 parent orientations its own orientation may stem from
% through the OR.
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
jobV.calcParentFromNeighborEnergy('variant');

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
% The count rises from 273 to 364, and the number of grains with fewer
% than 20 pixels from 54 to 136.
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
% then agrees as well, by a quarter, the option |'twinWeight'|.
% It does so only where it runs along the trace of the twin plane, as a
% coherent twin boundary does, within the option |'traceTolerance'| of 20
% degrees.

jobT = parentGrainReconstructor(ebsd,grains,job.p2c);
jobT.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent));

grainEBSD = jobT.calcParentEBSD;
[twinGrains,twinEBSD] = calcGrains(grainEBSD('Iron fcc'),...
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
% Without the option most of them are part of their host.
% The count rises from 273 to 296 parent grains, and 32% of the boundary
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
% <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|> lets
% every pixel choose between the parent orientation of its grain and the
% twins of that orientation.
% A pixel pays for the misfit of its own orientation to the parent
% orientation it takes.
% A boundary between host and twin pays for its length, and little where it
% runs along the trace of the twin plane, inside a child grain as well.
% It needs a reconstruction with the option |'twin'| and a map on a square
% or hexagonal grid.

jobT.calcTwinPixels;
pixelEBSD = jobT.calcParentEBSD;

%%
% The pixel step leaves the grains of the job as they are.
% Its result is the map returned by |calcParentEBSD|, which then holds the
% parent orientation of every pixel.
% The following lines show the maps before and after the step in a window
% of 90 by 60 micrometres.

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
% The pixel step changed the parent orientation of 2.6% of the pixels, from
% a host to its twin or back.
% It helps most on a map with retained austenite.
% A retained grain keeps its measured orientation, and the pixels of the
% child grains next to it choose host or twin against that orientation.
% On a map without retained austenite, as this one, the step changes
% little and is not always a gain.
%
% A misfit below 2 degrees costs a pixel nothing, and the option |'scale'|
% multiplies this bound.
% The option |'penalty'| prices a member that neither the child grain of a
% pixel nor a neighbouring child grain carries, so that no twin appears far
% from the others.
% The option |'traceWeight'|, 1/8 by default, is the price of a boundary
% along the trace relative to one across it.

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
% Inside the parent grains the agreement is high, 0.80 in the median.
% It is low for the child grains along a parent grain boundary, since part
% of their boundary faces another parent grain.
% A low value therefore says that the neighbourhood is divided, not that the
% choice is wrong.

%% The tolerance
%
% The |tolerance| is the one parameter that may need adjusting.
% It is the misorientation angle up to which two parent orientations count
% as agreeing, with a smooth transition.
% It has to cover the scatter between neighbouring child grains of one
% parent grain.
% The job summary lists that scatter as |c2c fit|: 80% of the boundaries
% between child grains fit the OR within 2.8 degrees.
% The following loop repeats the reconstruction at three tolerances.

tol = [3 5 7] * degree;
numGrains = zeros(size(tol)); agreement = zeros(size(tol));
for k = 1:length(tol)

  jobS = parentGrainReconstructor(ebsd,grains,job.p2c);
  jobS.calcParentFromNeighborEnergy('tolerance',tol(k));
  agreement(k) = median(jobS.grains.prop.agreement,'omitnan');

  ebsdS = jobS.calcParentEBSD;
  numGrains(k) = length(calcGrains(ebsdS('Iron fcc'),'angle',5*degree));

end

agreement
numGrains

%%
% At 3 degrees the tolerance is of the size of the scatter.
% The median agreement drops to 0.59 and the map breaks into 303 parent
% grains.
% At 5 and at 7 degrees the result is almost the same, 273 and 282 parent
% grains.
% A tolerance far above the scatter blurs the difference between the
% candidates of a grain, which lie as close as 3.4 and 10.3 degrees for
% this OR.

%% Another orientation relationship
%
% The method does not depend on the phases.
% In the titanium map of <TiBetaReconstruction.html Parent Beta
% Reconstruction> the Burgers OR leaves every alpha grain six candidate beta
% orientations.
% The map also holds a little retained beta.
% A grain of the parent phase takes part with its measured orientation as
% its only candidate.
% The option |'retained'| set to |false| leaves such grains out.

mtexdata alphaBetaTitanium
[grains,ebsd] = calcGrains(ebsd,'threshold',1.5*degree);
numAlphaGrains = length(grains('Ti (alpha)'))

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.Burgers(job.csParent,job.csChild);
job.calcParentFromNeighborEnergy;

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

isLarge = parentGrains.numPixel >= 1000;
numLargeGrains = nnz(isLarge)
largeShare = sum(parentGrains(isLarge).area) ./ sum(parentGrains.area)

%%
% The 45,606 alpha grains end in 16 large beta grains, which hold 99% of
% the reconstructed area.
% The black dots are beta grains of a few pixels.

%% The model behind the neighbour energy
%
% Let $P_i$ be the candidate chosen for the child grain $i$.
% The choice makes the *neighbour energy*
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
% The weight 0.1 is the option |'ownWeight'|.
% The field is iterated ten times, the option |'fieldRounds'|, and retained
% parent grains keep their orientation.
%
% With a twin, neighbouring grains whose parent orientations agree or are
% twins of one host orientation form a region.
% |calcTwinPixels| gives every pixel $p$ of a region a member $x_p$, the
% host or one of its twins, such that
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
% |calcTwinPixels| minimises $E_{\mathrm{px}}$ by expansion moves.

%% References
%
% * R. Hielscher, T. Nyyssönen, F. Niessen, and A. A. Gazder,
% <https://doi.org/10.1016/j.mtla.2022.101399 The variant graph approach to
% improved parent grain reconstruction>, _Materialia_ 22 (2022), 101399,
% introduces the candidates of the child grains as the unknowns of the
% reconstruction.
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

%% Next
%
% <MaParentGrainRegion.html Parent Grain Reconstruction by Regions>
% reconstructs the same map by another energy, which fits one host
% orientation per parent grain and separates its twins in a second step.
% <MaParentGrainVariant.html Parent Grain Reconstruction by the Variant
% Graph> clusters the candidates of the child grains instead.
