%% Advanced Parent Grain Reconstruction
%
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% reconstructs austenite grains in three calls:
%
% # <parentGrainReconstructor.calcParentFromNeighborEnergy.html
% |calcParentFromNeighborEnergy|> chooses the parent orientations,
% # <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|>
% separates host and twin pixel by pixel,
% # <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> merges the
% result into parent grains.
%
% This page shows on the same map what the options of the first two do.
% It closes with the model behind the method.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Set up the job
%
% The child grains and the fitted orientation relationship (OR) are those of
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');
grains = smoothBoundary(grains);

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child;

%%
% The first reconstruction uses the defaults.
% It serves as the reference for the options below.

job.calcParentFromNeighborEnergy

plot(job.parentGrains,'ipfz','noBoundary','figSize','large')

%%
% Every child grain is coloured by its parent orientation.
% The parent grains stand out as areas of almost the same colour.
% Within some of them the colour changes slowly, because the parent
% orientation varies within the grain.

%% How well the neighbours agree
%
% The property |agreement| is the share of the boundary of a child grain
% along which the neighbours agree with its parent orientation.
% It is 1 for a grain whose neighbours all have the same parent orientation,
% and 0 for a grain that stayed a child grain.

plot(job.grains,job.grains.prop.agreement,'noBoundary','figSize','large')
mtexColorbar('title','agreement')

%%
% The agreement is high inside the parent grains.
% It is lower along their boundaries, since a child grain there also faces
% another parent grain.
% A low value therefore says that the neighbourhood is divided, not that the
% parent orientation is wrong.
% Only in the lower left corner many grains agree with nearly none of their
% neighbours.
% They lie along a scratch, where the orientations are badly measured.

%% Annealing twins
%
% With the defaults a boundary between a host and its annealing twin counts
% as a disagreement, like any boundary between two parent grains.
% The option |'twin'| names the misorientation of the twin.
% A boundary between host and twin then agrees by a quarter, the option
% |'twinWeight'|.
% This holds only for a boundary along the trace of the twin plane, up to
% an angle of 20 degrees, the option |'traceTolerance'|.
%
% <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|> needs a
% reconstruction with this option.
% It then lets every pixel choose between the host and its twins, and cuts
% the child grains whose pixels choose differently.

jobT = parentGrainReconstructor(ebsd,grains,job.p2c);
jobT.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent));
grainwise = jobT.parentGrains;

jobT.calcTwinPixels('alpha',12);

%%
% The three maps show the same detail with the defaults, with the option
% |'twin'|, and after the pixel step.

newMtexFigure('layout',[1 3],'figSize','huge');
plot(job.parentGrains,'ipfz','micronbar','off')
xlim([50 105]), ylim([25 70])
mtexTitle('defaults')

nextAxis
plot(grainwise,'ipfz','micronbar','off')
xlim([50 105]), ylim([25 70])
mtexTitle('with twin')

nextAxis
plot(jobT.parentGrains,'ipfz','micronbar','off')
xlim([50 105]), ylim([25 70])
mtexTitle('with twin, pixel by pixel')

%%
% With the defaults the light green twin is one broad band.
% With the option |'twin'| the dark green host reappears within the band, but
% the twin breaks up into single child grains.
% The pixel step turns them into a thin lamella with straight sides.

%% Options of the pixel step
%
% The pixel step weighs the misfit of the pixels against the length of the
% boundary between host and twin.
%
% * |'scale'| widens the misfit that costs nothing, 2 degrees at the default
% 1. A larger value suits a map with a larger scatter.
% * |'traceWeight'| is the price of a boundary along the trace of the twin
% plane relative to one across it, 1/8 by default.
% * |'penalty'| is the price of a twin that no child grain nearby has. It
% keeps noisy pixels from opening new twins.
% * |'radius'| is the distance in pixels over which the misfit is averaged,
% 2 by default.
%
% On a map with retained austenite a retained grain keeps its measured
% orientation.

%% The parent field and the variant
%
% A child orientation may stem from 24 parent orientations through the OR,
% its *candidates*.
% A single child grain misses the OR by a degree or two, and so does the
% parent orientation computed from it.
% |calcParentFromNeighborEnergy| therefore gives a child grain the *parent
% field* at its place: the mean of the chosen candidates of the grains
% around it that agree.
%
% With the flag |'variant'| every child grain keeps its chosen candidate
% itself, exactly in the OR with its child orientation.

jobV = parentGrainReconstructor(ebsd,grains,job.p2c);
jobV.calcParentFromNeighborEnergy('variant');

omega = angle(job.parentGrains.meanOrientation,...
  jobV.parentGrains.meanOrientation) ./ degree;

% a line plot must not reuse the map figure - its axes leave no room for labels
close all
histogram(omega,'BinMethod','sqrt','EdgeColor','auto')
xlabel('angle between parent field and chosen candidate (degrees)')
ylabel('number of child grains')

%%
% Most candidates lie one or two degrees from the parent field, some more
% than three.
% This is the scatter the field removes.
% It matters for the merge, as the number of parent grains shows:

job.mergeSimilar('threshold',2.5*degree);
jobV.mergeSimilar('threshold',2.5*degree);

numParentGrains = [length(job.parentGrains) length(jobV.parentGrains)]

%%
% With the parent field a threshold of 2.5 degrees merges almost all child
% grains of a parent grain.
% With the candidates themselves many of them stay separate, and the
% threshold has to be larger.

%% The tolerance
%
% Two parent orientations agree if their misorientation angle is well below
% the |'tolerance'|, 5 degrees by default.
% It is the one option that may need adjusting to the map.
% It has to exceed the scatter between the child grains of one parent grain,
% which the job summary lists as |c2c fit|.

tolerance = [3 5 7] * degree;
medianAgreement = zeros(1,3); numParentGrains = zeros(1,3);
for k = 1:3

  jobS = parentGrainReconstructor(ebsd,grains,job.p2c);
  jobS.calcParentFromNeighborEnergy('tolerance',tolerance(k));
  medianAgreement(k) = median(jobS.grains.prop.agreement,'omitnan');

  jobS.mergeSimilar('threshold',2.5*degree,'minPixel',25,'alpha',12);
  numParentGrains(k) = length(jobS.parentGrains);

end
medianAgreement
numParentGrains

%%
% At 3 degrees the tolerance is close to the scatter, and the neighbours
% agree along a much smaller share of the boundary.
% The agreement always grows with the tolerance, so it does not tell which
% tolerance is best.
% The number of parent grains changes only a little.
% A tolerance far above the scatter is no improvement either, since it blurs
% the difference between the candidates of a grain, some of which lie only a
% few degrees apart.

%% Another orientation relationship
%
% The method works for any pair of phases with an OR.
% In the titanium map of <TiBetaReconstruction.html Parent Beta
% Reconstruction> the Burgers OR leaves every alpha grain six candidate beta
% orientations.
%
% The map also holds a little retained beta.
% A grain of the parent phase takes part with its measured orientation as
% its only candidate.
% With the option |'retained'| set to |false| such grains are left out.

mtexdata alphaBetaTitanium
[grains,ebsd] = calcGrains(ebsd,'threshold',1.5*degree);

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.Burgers(job.csParent,job.csChild);
job.calcParentFromNeighborEnergy;
childGrains = job.parentGrains;

job.mergeSimilar('threshold',2.5*degree,'minPixel',25);
parentGrains = smoothBoundary(reduceBoundary(job.parentGrains,3));

ipfKey = ipfColorKey(job.csParent);
ipfKey.ipfDirection = vector3d.Y;

plot(childGrains,ipfKey.orientation2color(childGrains.meanOrientation),...
  'noBoundary','figSize','large')
hold on
plot(parentGrains.boundary('Ti (BETA)','Ti (BETA)'),'lineWidth',3)
hold off

%%
% The colours are the parent orientations of the single alpha grains, the
% lines the beta grains they merge into.
% More than 45,000 alpha grains end in a few large beta grains.
% The slow change of the colour within a beta grain shows how far its
% orientation varies.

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
% The option |'depth'| lets the support reach beyond the neighbours, along
% chains of agreeing candidates over as many further grains.
% The option |'chain'| is the weight of the chains.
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
