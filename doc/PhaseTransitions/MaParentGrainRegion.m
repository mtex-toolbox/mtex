%% Parent Grain Reconstruction by Regions
%
% This page reconstructs prior austenite grains and their annealing twins
% from a martensite EBSD map with the *region energy*.
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% chooses a parent orientation for every child grain from the agreement of
% its neighbours.
% The region energy instead fits one host orientation to every parent grain.
% It works in two steps. The first finds the parent grains up to annealing
% twins on the child grains. The second decides for every pixel whether it
% belongs to the host or to one of its twins.
%
% An *annealing twin* of austenite is a region rotated by 60 degrees about
% the normal of a {111} plane against its host, the $\Sigma 3$
% relationship.
% A host has four such twins, one for each {111} plane.
% A *family* is a host together with its twins.
% Both steps choose their result as the minimum of an energy, so they need
% no thresholds on votes or probabilities.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Segment the measured martensite
%
% A grain is a phase-homogeneous, spatially connected region of EBSD pixels.
% A 2-degree threshold separates the child grains.

[grains,ebsd] = calcGrains(ebsd,'angle',2*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');
grains = smoothBoundary(grains)

plot(ebsd('Iron bcc'),'ipfz','figSize','large')
hold on
plot(grains.boundary)
hold off

%% Fit the orientation relationship
%
% The reconstruction needs the orientation relationship (OR) between
% austenite and martensite. We start from Kurdjumov-Sachs and fit it to the
% child-to-child misorientations of the map with
% <parentGrainReconstructor.calcParent2Child.html |calcParent2Child|>.

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child

%%
% Through the fitted OR every child grain has 24 candidate parent
% orientations, one for each variant.
% A child grain fits a family when one of its candidates lies close to the
% host or to one of the four twins of the host.
% The angle between the two is the *misfit* of the child grain.

%% Step 1: parent grains up to twins
%
% <parentGrainReconstructor.calcParentFromRegionEnergy.html
% |calcParentFromRegionEnergy|> partitions the child grains into connected
% families and gives each family a host orientation.
% It balances two costs.
% Every child grain pays for its misfit, weighted by its area.
% Every family pays for the length of its boundary.
% A misfit below 2 degrees costs nothing, and from 7 degrees on the cost
% stays constant, so a badly fitting grain cannot dominate the result.
% The option |'twin'| names the twin of the families, here $\Sigma 3$.
% The same call gives every child grain a member of its family, the host or
% one of its twins, which step 2 below refines pixel by pixel.

job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))

numFamilies = numel(job.familyHost)

%%
% |job.familyId| holds the family of every grain and |job.familyHost| the
% host of every family.
% We colour each transformed child grain by the host of its family and draw
% the boundaries between families.

isT = job.isTransformed;
plot(job.grains(isT),job.familyHost(job.familyId(isT)),'figSize','large')

familyOf = zeros(max(job.grains.id),1);
familyOf(job.grains.id) = job.familyId;
gB = job.grains(isT).boundary(job.csParent.mineral,job.csParent.mineral);
f = familyOf(gB.grainId);
gB = gB(f(:,1) ~= f(:,2) & all(f > 0,2));

hold on
plot(gB,'lineWidth',2,'lineColor','w')
hold off

%%
% The boundaries outline the prior austenite grains.
% A twin inside an austenite grain carries no boundary here, since it
% belongs to the family of its host.

%% The scale of the misfit
%
% How well child grains fit their parent depends on the map: on its
% deformation, its indexing and how exactly one OR describes it.
% The free zone of 2 degrees and the cap of 7 degrees are therefore scaled
% by a factor |k| measured on the map itself.
% |k| is the median misfit of the child grains of well supported families,
% those holding three packets or more, divided by 1.6 degrees.
% With fewer than five such families |k| stays one.
% A packet is a group of variants that share one {111} plane of the parent.
% The partition is computed again with the new |k| until |k| settles.

k = job.familyScale

%%
% |k| does not fall below one. A larger value says that the child grains of
% this map fit their parents less closely than the reference of 1.6 degrees.
% The option |'scale'| fixes |k| instead of measuring it.

%% Step 2: host and twins pixel by pixel
%
% Inside every family, step 2 decides for every pixel whether it belongs
% to the host or to one of its four twins.
% A host and its twin share the packet on the twin plane, whose variants lie
% only a degree or two apart. The segmentation can therefore merge laths of
% that packet on both sides of a twin boundary into one child grain, and no
% choice per child grain could put the twin boundary where it is.
% Every pixel pays for the misfit of its own child orientation to its
% member. A boundary between host and twin inside a child grain is cheap
% along the trace of the twin plane, the line in which that {111} plane
% cuts the section, and expensive across it; between child grains it costs
% less along the trace as well. A twin boundary can then run straight along
% its trace through the child grains that straddle it.
% A pixel pays extra for a member that neither its child grain nor a
% neighbouring one carries, so that no twin is invented far from the
% others.
%
% <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|> carries
% out this step, and <parentGrainReconstructor.calcParentEBSD.html
% |calcParentEBSD|> gives every pixel the parent orientation of its member.
% A child grain whose pixels take different members is cut along them, and
% the pieces are the child grains of the job from then on.
% We colour every pixel by its parent orientation and let its opacity show
% the fit of its child orientation to the OR, |parentEBSD.fit|, the angle
% between the misorientation from the parent to the child and the nearest
% variant of the OR: opaque for a perfect fit, fading out towards 5 degrees.

job.calcTwinPixels('alpha',12)
parentEBSD = job.calcParentEBSD;

%%
ebsdP = parentEBSD('Iron fcc');

color = ipfColorKey(ebsdP).orientation2color(ebsdP.orientations);
alpha = max(0,1 - ebsdP.fit / (5*degree));
alpha(isnan(alpha)) = 0;

plot(ebsdP,color,'faceAlpha',alpha,'figSize','large','micronbar','off')

%%
% Most pixels fit the OR within two degrees. Pale pixels run along the
% boundaries between laths and between parent domains, where the orientations
% of the martensite are least certain. Two long straight pale lines cross the
% map regardless of its grains, most likely scratches.

%% Parent grains of the pixels
%
% <parentGrainReconstructor.calcParentGrainsPixel.html |calcParentGrainsPixel|>
% makes parent grains of the pixel members: the connected pixels of one
% family and one member form a host or a twin domain. Pixels that fit the OR
% worse than 3.5 degrees, and parent pixels without orientation, are filled,
% and the boundaries are drawn straight through them. A boundary between two
% domains of one family is a twin boundary; we draw it in red.

[parentGrains,parentEBSD2] = job.calcParentGrainsPixel('maxFit',3.5*degree,'alphaCrack',15);
parentGrains = smoothBoundary(parentGrains,100);

gBP = parentGrains.boundary('Iron fcc','Iron fcc');
famP = reshape(parentGrains.familyId(parentGrains.id2ind(gBP.grainId)),[],2);
inFamily = famP(:,1) == famP(:,2);

plot(parentGrains,'ipfz','figSize','large','linewidth',3)
hold on
plot(gBP(inFamily),'lineColor','r','linewidth',2)
hold off

%%
% Each colour is one parent domain.
% Narrow bands of a different colour inside a parent grain are twins.

%% Twin domains
%
% |parentGrains.twinId| is 0 for a host, 1 to 4 for the twin on that
% {111} plane and 5 to 16 for a twin of a twin.
% We grey out the hosts and draw boundaries between families in black,
% boundaries between a host and its twins in red.

isTwin = parentGrains.twinId > 0;

plot(parentGrains(~isTwin),'faceColor',[0.85 0.85 0.85],'figSize','large')
hold on
plot(parentGrains(isTwin),parentGrains(isTwin).meanOrientation)
plot(gBP(~inFamily),'lineWidth',2)
plot(gBP(inFamily),'lineColor','r','lineWidth',2)
hold off

%%
% Most twins are bands crossing their host from boundary to boundary.
% Their red boundaries are straight, as twin boundaries along a {111}
% plane are.

%% Twin fraction
%
% The twin fraction is the area of the twin domains over the area of all
% families.

area = parentGrains.area;
hasFamily = parentGrains.familyId > 0;
twinFraction = sum(area(isTwin)) / sum(area(hasFamily))

%%
% The share of the families that hold at least one twin:

fam = parentGrains.familyId(hasFamily);
twinned = accumarray(fam(:),isTwin(hasFamily),[],@max);
twinnedFamilies = mean(twinned(unique(fam)))

%%
% The twin boundaries can also be measured as a fraction of the length of
% all boundaries between parent domains.

twinBoundaryFraction = sum(gBP(inFamily).segLength) / sum(gBP.segLength)

%% Twin boundaries by misorientation
%
% A twin boundary separates two domains in the $\Sigma 3$ relationship.
% The misorientation between the mean orientations of the domains on both
% sides of a boundary gives an independent check: we compare it with
% <CSLBoundaries.html CSL(3)>.

oriA = parentGrains('id',gBP.grainId(:,1)).meanOrientation;
oriB = parentGrains('id',gBP.grainId(:,2)).meanOrientation;
isSigma3 = angle(inv(oriA) .* oriB,CSL(3,job.csParent)) < 2*degree;

sigma3InsideFamilies = sum(gBP(isSigma3 & inFamily).segLength) / ...
  sum(gBP(inFamily).segLength)
sigma3BetweenFamilies = sum(gBP(isSigma3 & ~inFamily).segLength) / ...
  sum(gBP(isSigma3).segLength)

%%
% Nearly every boundary inside a family is a $\Sigma 3$ boundary between a
% host and its twin. The few others are $\Sigma 9$ boundaries, where two
% twins of one host on different planes meet, or boundaries whose domains,
% as means of their pixels, miss the $\Sigma 3$ relationship by more than
% 2 degrees. No $\Sigma 3$ boundary lies between two families: two
% neighbouring domains in the $\Sigma 3$ relationship fit one family, so
% step 1 joins them.

%% The parent orientation within the domains
%
% With the option |'exactOR'|, every pixel gets the parent orientation that
% its own child orientation predicts under the exact OR.
% Of the 24 candidates, it takes the one nearest the orientation of its
% member.
% We keep the domains of |parentGrains| as grains of this map.

parentX = job.calcParentEBSD('exactOR');
parentX.grainId = parentEBSD2.grainId;
ebsdX = parentX('Iron fcc');

plot(ebsdX,'ipfz','figSize','large')
hold on
plot(gBP(inFamily),'linewidth',2,'lineColor','r')
plot(gBP(~inFamily),'linewidth',3)
hold off

%%
% The colour varies inside a domain.
% The misorientation angle between every pixel and the orientation of its
% domain measures this variation.

inDomain = ebsdX.grainId > 0;
omega = nan(size(ebsdX));
omega(inDomain) = angle(ebsdX(inDomain).orientations,...
  parentGrains('id',ebsdX(inDomain).grainId).meanOrientation);

plot(ebsdX,omega./degree,'figSize','large')
setColorRange([0 5])
mtexColorbar('title','misorientation to the domain (degree)')
hold on
plot(gBP(inFamily),'linewidth',2,'lineColor','r')
plot(gBP(~inFamily),'linewidth',3)
hold off

%%
% Most pixels lie 1 to 2 degrees from the orientation of their domain.
% The larger deviations form streaks along the laths, so the variation
% follows the individual laths rather than a smooth gradient across a grain.
% Along the red twin boundaries the deviation is no larger than inside the
% domains: the pixels on both sides fit the member they were given.
% The median deviation from the orientation of the domain:

medianDeviation = median(omega(~isnan(omega))) / degree

%% Alternative: step 2 grain by grain
%
% Without |calcTwinPixels| every child grain keeps the one member that
% |calcParentFromRegionEnergy| gives it, the host or one of its twins; a
% boundary between two of them costs less where it runs along the trace of
% the twin plane.
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> then merges
% neighbouring grains of one family on the same member into one domain.

jobG = parentGrainReconstructor(ebsd,grains);
jobG.p2c = job.p2c;
jobG.calcParentFromRegionEnergy('twin',CSL(3,jobG.csParent))

jobG.mergeSimilar
jobG.mergeSimilar('threshold',3*degree)

parentGrainsG = smoothBoundary(jobG.parentGrains);
plot(parentGrainsG,'ipfz','figSize','large')

%%
% The twin fraction of the grain route:

isTwinG = parentGrainsG.twinId > 0; areaG = parentGrainsG.area;
twinFractionGrains = sum(areaG(isTwinG)) / sum(areaG(~isnan(parentGrainsG.twinId)))

%%
% The pixels whose parent orientation differs between the two routes by
% more than 5 degrees have taken another member than their child grain. We
% mark them in black.

parentEBSDG = jobG.calcParentEBSD;
isFcc = parentEBSD.phaseId == parentEBSD.cs2phaseId(job.csParent) & ...
  parentEBSDG.phaseId == parentEBSDG.cs2phaseId(job.csParent);
moved = false(size(parentEBSD));
moved(isFcc) = angle(parentEBSD(isFcc).orientations,parentEBSDG(isFcc).orientations) > 5*degree;
movedFraction = nnz(moved) / nnz(isFcc)

plot(parentEBSD('Iron fcc'),'ipfz','figSize','large')
hold on
plot(parentEBSD(moved),'faceColor','k')
hold off

%%
% The moved pixels form thin strips along the twin traces: there the pixel
% route has shifted a twin boundary through the child grains, or cut off
% the part of a child grain that lies across it. The grain route is faster
% and enough where no child grain straddles a twin boundary.

%% References
%
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction
% from partially or fully transformed microstructures in MTEX>, _Journal
% of Applied Crystallography_ 55 (2022), 180-194, defines the generic MTEX
% reconstruction framework and the |parentGrainReconstructor| class.
% * T. Nyyssönen, M. Isakov, P. Peura, and V.-T. Kuokkala,
% <https://doi.org/10.1007/s11661-016-3462-2 Iterative determination of the
% orientation relationship between austenite and martensite from a large
% amount of grain pair misorientations>, _Metallurgical and Materials
% Transactions A_ 47 (2016), 2587-2590, gives the OR-fitting method.
% * H. Isack and Y. Boykov,
% <https://doi.org/10.1007/s11263-011-0474-7 Energy-based geometric
% multi-model fitting>, _International Journal of Computer Vision_ 97
% (2012), 123-147, gives the PEARL scheme by which
% |calcParentFromRegionEnergy| minimises the energy of step 1.
% * Y. Boykov, O. Veksler, and R. Zabih,
% <https://doi.org/10.1109/34.969114 Fast approximate energy minimization
% via graph cuts>, _IEEE Transactions on Pattern Analysis and Machine
% Intelligence_ 23 (2001), 1222-1239, gives the expansion moves that
% minimise the energies of step 2.

%% Next
%
% <MaParentGrainVariant.html Parent Grain Reconstruction by the Variant
% Graph> reconstructs the same map by clustering the candidates of the
% child grains.
% <TiBetaReconstruction2.html Parent Beta Reconstruction by Energy
% Minimisation> applies the region energy to a titanium alloy.
