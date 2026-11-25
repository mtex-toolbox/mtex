%% Parent Austenite Reconstruction with Twins
%
% This page reconstructs prior austenite grains from a martensite EBSD map
% in two steps. The first finds the parent grains up to annealing twins.
% The second separates every such parent into its host and twin domains.
%
% An *annealing twin* of austenite is a region rotated by 60 degrees about
% a <111> axis against its host, the $\Sigma 3$ relationship.
% A host has four such twins, one for each {111} plane.
% A *family* is a host together with its twins.
% Both steps choose their result as the minimum of an energy of the child
% grains, so they need no thresholds on votes or probabilities.

plottingConvention.default('y↑→x');
mtexdata martensite

%% Segment the measured martensite
%
% A grain is a phase-homogeneous, spatially connected region of EBSD pixels.
% A 3-degree threshold separates the child grains, as on
% <MaParentGrainReconstruction.html Parent Austenite Reconstruction>.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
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
% <parentGrainReconstructor.calcParentFromEnergy.html
% |calcParentFromEnergy|> partitions the child grains into connected
% families and gives each family a host orientation.
% It balances two costs.
% Every child grain pays for its misfit, weighted by its area.
% Every family pays for the length of its boundary.
% A misfit below 2 degrees costs nothing, and from 5 degrees on the cost
% stays constant, so a badly fitting grain cannot dominate the result.
% The option |'twin'| names the twin of the families, here $\Sigma 3$.
% The same call carries out step 2 below as well.

job.calcParentFromEnergy('twin',CSL(3,job.csParent))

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
% The free zone of 2 degrees and the cap of 5 degrees are therefore scaled
% by a factor |k| measured on the map itself.
% |k| is the median misfit of the child grains of well supported families,
% those holding three packets or more, divided by 1.6 degrees.
% A packet is a group of variants that share one {111} plane of the parent.
% The partition is computed again with the new |k| until |k| settles.

k = job.familyScale

%%
% A value below one says that the child grains of this map fit their
% parents more closely than the reference of 1.6 degrees.
% The option |'scale'| fixes |k| instead of measuring it.

%% Step 2: host and twins
%
% |calcParentFromEnergy| has also decided, inside every family, whether a
% child grain belongs to the host or to one of its four twins.
% A boundary between two of them costs less where it runs along the trace
% of the twin plane, the line in which that {111} plane cuts the section.
% The member holding the most area of a family is taken as its host.
% Every child grain is then transformed to the parent orientation that its
% own variant of the OR predicts, the variant nearest its member.

plot(job.parentGrains,'ipfz','figSize','large')

%%
% Every transformed child grain keeps its own parent orientation, so the
% colour varies inside a parent grain.
% This spread shows how much the parent orientation varies within one
% austenite grain, from its deformation before the transformation and from
% the scatter of the transformation itself.

%% Merge the host and twin domains
%
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> merges
% neighbouring grains of one family on the same member into one domain.
% The orientation of a domain is the mean of the orientations of its grains.

job.mergeSimilar

parentGrains = smoothBoundary(job.parentGrains);

plot(parentGrains,'ipfz','figSize','large')

%%
% Each colour is one parent domain.
% Narrow bands of a different colour inside a grain of step 1 are twins.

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

familyOf(job.grains.id) = job.familyId;
gB = parentGrains.boundary(job.csParent.mineral,job.csParent.mineral);
inFamily = familyOf(gB.grainId(:,1)) == familyOf(gB.grainId(:,2));

plot(gB(~inFamily),'lineWidth',2)
plot(gB(inFamily),'lineColor','r','lineWidth',2)
hold off

%%
% Most twins are bands crossing their host from boundary to boundary.
% Their red boundaries are straight, as twin boundaries along a {111}
% plane are.

%% Twin fraction
%
% The twin fraction is the area of the twin domains over the area of all
% families. Retained austenite grains belong to no family and are left out.

area = parentGrains.area;
hasFamily = ~isnan(parentGrains.twinId);
twinFraction = sum(area(isTwin)) / sum(area(hasFamily))

%%
% The share of the families that hold at least one twin:

familyOfParent = job.familyId(job.isParent);
twinned = accumarray(familyOfParent(hasFamily),isTwin(hasFamily),[],@max);
twinnedFamilies = mean(twinned(unique(familyOfParent(hasFamily))))

%%
% The twin boundaries can also be measured as a fraction of the length of
% all boundaries between parent domains.

twinBoundaryFraction = sum(gB(inFamily).segLength) / sum(gB.segLength)

%% Twin boundaries by misorientation
%
% A twin boundary separates two domains in the $\Sigma 3$ relationship.
% The misorientation between the domains on both sides of a boundary gives
% an independent check: we compare it with <CSLBoundaries.html CSL(3)>.
% The misorientations stored in |gB| are those of the measured martensite,
% so we take the mean orientations of the two parent domains instead.

oriA = job.grains('id',gB.grainId(:,1)).meanOrientation;
oriB = job.grains('id',gB.grainId(:,2)).meanOrientation;
isSigma3 = angle(inv(oriA) .* oriB,CSL(3,job.csParent)) < 2*degree;

sigma3InsideFamilies = sum(gB(isSigma3 & inFamily).segLength) / ...
  sum(gB(inFamily).segLength)
sigma3BetweenFamilies = sum(gB(isSigma3 & ~inFamily).segLength) / ...
  sum(gB(isSigma3).segLength)

%%
% A boundary between a host and its twin is a $\Sigma 3$ boundary.
% Two twins of one host on different planes meet in a $\Sigma 9$ boundary.
% And the orientation of a domain is the mean of its grains, so a host and
% its twin can miss the $\Sigma 3$ relationship by more than 2 degrees.
% Both are why not every boundary inside a family counts as $\Sigma 3$.
% No $\Sigma 3$ boundary lies between two families: two neighbouring domains
% in the $\Sigma 3$ relationship fit one family, so step 1 joins them.

%% Reconstruct the parent EBSD map
%
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> assigns a
% parent orientation to every transformed pixel.

parentEBSD = job.calcParentEBSD;

plot(parentEBSD('Iron fcc'),'ipfz','figSize','large')
hold on
plot(gB(~inFamily),'lineWidth',2)
plot(gB(inFamily),'lineColor','r','lineWidth',1)
hold off

%%
% The pixel map follows the host and twin domains.
% White pixels were notIndexed in the martensite map and have no parent
% orientation.
% Inside a domain the colour varies slightly, because every pixel keeps the
% parent orientation that its own child orientation predicts.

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

%% Next
%
% <MaParentGrainReconstruction.html Parent Austenite Reconstruction>
% reconstructs the same map through the variant graph and shows how to
% classify the variants and packets of the reconstructed parents.
% <TransformationTexture.html Transformation Texture> uses the OR to predict
% how a parent texture transforms into the child variants.
