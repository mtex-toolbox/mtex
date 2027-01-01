# MTEX Technical Changelog

What changed under the hood, release by release: the symptom, the cause, what was
done about it, and the numbers or issue it was measured against. Written for
developers and coding agents working on MTEX.

The changelog for users is `doc/GeneralConcepts/changelog.m`, published as
[Changelog](https://mtex-toolbox.github.io/changelog.html). Releases up to and
including 6.1 have one combined list there and no entry here.

## MTEX 7.3.1 - 01/2027

### Spherical and Orientation Functions

- The harmonic code took the direction of the two-fold axis perpendicular to Z from the
  point group id, which fits the default alignment of 321 and 312 only. For a trigonal
  group with X||a the symmetry relations of the coefficients were those of another group:
  5000 orientations of -3m1 within 5 degree of one center, halfwidth 10 degree, gave a
  maximum of 159 by `calcDensity` for 244.8 by the direct kernel sum, now 244.4, and
  `SO3FunHarmonic.quadrature` returned half of the maximum. `symmetry/rhoPerpZ` gives the
  polar angle of the axis from the group elements, and `symmetriseFourierCoefficients`,
  `symmetriseWignerCoefficients`, `wignerTrafo` and `adjoint` hold for any angle
- `fundamentalRegionEuler` had the same defect: for 321 with X||a on both sides and
  `'ABG'` its box held 49 percent of the orientations, now all. For 121 or 321 with 211 or
  312 the box is another one of the same size in the default alignment as well
- `uniqueQuadratureSO3Grid` identifies the nodes by the action of the two-fold axes on the
  Euler angles, in place of one case per pair of groups. The unique nodes of a
  `quadratureSO3Grid` are other representatives and slightly fewer, and some pairs of
  groups need a smaller bandwidth
- `rotate` of an `SO3FunRBF`, `SO3FunCBF`, `SO3FunBingham` or `SO3FunMLS` dropped a symmetry
  the rotation breaks, but kept the single center, fibre or axis that had stood for all its
  copies. The copies are now components of their own (`geometry_tools/rotateNodes`), 24 per
  center for 432, and an `SO3FunBingham` that loses its symmetry becomes an `SO3FunHandle`.
  Maximum after `rotate(f,rot,'right')` with 432, old -> new, which is the value of
  `f.eval(ori * inv(rot))`: RBF of halfwidth 10 degree 1016 -> 63.6, gamma fibre
  91.9 -> 11.5, Bingham 85.3 -> 3.8
- `SO3FunHarmonic/rotate_outer` by an orientation used `WignerD` of the orientation, the
  mean over its symmetric copies; it takes the plain rotation now. For an RBF of halfwidth 10
  degree and the inverse of Nishiyama-Wassermann the maximum was 11.1 for 64.0. The other
  classes turned one copy only and stayed in the old frame. Scripts that used the mean as
  the child texture need `transformODF`
- `dropSymmetry` takes orientations: the group of the frame an orientation leads to is kept
  only if the orientation maps it into the group of the function, as a change of the
  reference frame does and most orientation relationships do not
- `transformODF(odfP,p2c,'variantSelection',vSel)` stopped with too many input arguments.
  The form `transformODF(odfP,p2c,vSel)` divided the chances by their mean over the parents of a
  child instead of their sum over the variants of a parent, and the mean of the child ODF
  was 0.96 in an example. The option takes an `SO3Fun`, weights or a number, in the order of
  `orientation/variants`, and the child ODF agrees with drawn variants. It is expanded up to
  `maxSO3Bandwidth` unless `'bandwidth'` is given. Without a selection the parent ODF is
  rotated in harmonic form: 0.08 s for 0.43 s
- `SO3FunBingham/eval` counted improper symmetry elements as copies, the mean was 0.5 for
  m-3m, mmm and -43m
- `SO3FunCBF/eval` mixed up the weights of crystal directions of different multiplicity:
  {111} and {100} in equal parts had the maximum 6.6 for 7.7. One h with several r, or
  several h with one r, is one component each, and `discreteSample` works for them
- `SO3FunMLS` of odd degree with a symmetry on the left only did not align the sign of the
  quaternions with the reference
- `SO3FunHarmonic.quadrature`, `adjoint` and `evalEquispacedFFT` work at bandwidth 0 and 1,
  where the grid of a high symmetry has a single node in some directions

### Orientation Grids

- `equispacedSO3Grid` left gaps for some pairs of groups with two-fold axes perpendicular
  to Z on both sides. These reflect alpha at the normal to the axis of SS, where the halved
  interval of alpha has to start; it started at 0. Largest distance to a node at 5 degree
  resolution: 321 with X||a on both sides 26.8 -> 4.7 degree, 211 with 211 45.9 -> 4.8
- For CS 23 or 432 and SS no subgroup of it the nodes were cut by the region about the
  identity, which the rotations of SS do not map onto itself: 23 with 3 30.5 -> 4.4 degree,
  432 with 622 9.9 -> 4.9. These pairs are cut by the four-fold axis closest to Z
- `'maxAngle'` without `'center'` cut gamma to the radius as well, which left gaps and put
  nodes outside of the ball (1 with 112, 100 degree: gap of 65 degree)
- `SO3Grid/find` returned a far node as the nearest. It folded alpha with the wrong period
  for 3, 4 and 6 fold axes in SS, left out a third of the symmetric copies for SS 432 and a
  sixth for 23, and took the nearest gamma in a single column, which has a hole where the
  nodes outside of a cubic region are cut. The period follows `multiplicityZ`, the copies
  are the inverses of `rotation_special`, and points farther than 0.8 times the resolution
  from their node are searched again by region. Largest distance to the node returned, 1000
  orientations at 5 degree: 321 twice 59.8 -> 5.4, 422 twice 45.9 -> 5.5, 622 twice
  30.1 -> 5.2, 432 twice 14.6 -> 3.5, 432 alone 18.5 -> 5.3. 1e5 orientations take 0.2 s
  more with 432 and 0.4 s more with 432 and 622
- `gridify` uses this lookup, and with it `calcKernelODF` and `doHClustering` for more than
  1000 orientations. 2000 misorientations within 5 degree of one center, halfwidth 10
  degree, density at the center: 622 twice 0.0 -> 19.4 for 20.4 without the grid, 422 twice
  6.8 -> 22.3 for 23.0
- `dot_outer(S3G,ori,'epsilon',r)` mixed up the orientations if SS has rotations other
  than those about Z: for 432 with 222 99 percent of the entries were wrong. The
  regularisation of `MLSSolver` builds its Laplacian from it, where 86 percent of the
  neighbours were missing; the evaluation of an `SO3FunRBF` handles the specimen
  symmetry itself and was right

## MTEX 7.3 - 12/2026

### Grain Reconstruction

- `calcGrains` drew the boundaries through cells the alpha closing had filled along the
  bisectors of the measured pixels around them, which gave a vertex on the medial axis
  of a closed crack and notches in clusters of notIndexed pixels. Inside the filled
  cells the boundaries are the shortest network of the same chains
  (`private/straightenInFill.m`): every chain runs straight between the cell corners it
  bends around, and every junction sits where its chains meet at 120 degrees unless a
  cell is in the way. Every measured pixel stays in its grain and no boundary crosses
  another. A region of filled cells at least half of which lie in a gap one cell wide
  between measured pixels of two grains, as where the beam spans two grains, keeps the
  bisectors. On the grain benchmark the smoothed boundaries lie 7.7 % closer to the
  true ones on maps with notIndexed patches fitted to forsterite and peridotite, and as
  close as the bisectors on maps with notIndexed lines along the boundaries.
  `'straighten',false` gives the bisectors
- `meanOrientation` and `GOS` of a grain were computed from the symmetric equivalents
  closest to its last pixel. In a grain wider than half the angle between two equivalents
  that pixel may lie far from the others, which tears the average apart. The equivalents
  closest to each of four pixels of the grain and then to the mean itself are averaged, and
  the tightest average is kept (`@EBSD/grainMeanRotation.m`, for 2D and 3D maps). With
  `'variational'` at 1.5 degree and minPixel 10 the mean of 110 of the 347 grains of
  ferrite with one dominant orientation was more than 1 degree from the tightest average
  of 25 further starts, now of 3; on martensite 687 of 4298, now 51. The means of
  forsterite with the default settings and of martensite at 3 degree are bit identical.
  0.4 s on the 10425 grains of martensite
- The closing counted the raster outside the map as empty, so the erosion opened every
  edge cell between two indexed edge pixels whatever alpha was. Outside the convex hull
  of the indexed pixels the material counts as present: sparse ferrite of EBSDFilling,
  outer boundary 295.6 -> 286.2 um for a perimeter of 280 um
- A notIndexed region whose wide part is closed off from the map border only by a neck
  narrower than 2*alpha became a notIndexed grain on the outer boundary. Such a mouth
  opens only as far as the largest smaller closing (alpha-1, alpha-2, ...) leaves it
  open, and the rule repeats while the exterior grows. Opening the whole mouth instead
  parted at alpha 6.1 two peridotite grains that alpha 2.1 joins across a 3-cell gap;
  a hole one filled cell from a hole that only joined the outside in the first pass
  stayed a grain (peridotite alpha 2.1: 726 -> 723 grains). The `'delaunay'` path
  has the same rule; its indexed grain counts change
  by 0 to 6 on peridotite, forsterite and small
- Two pixels of one orientation that touch only at a corner share no Voronoi segment,
  so the criterion never compared them and each was a grain of its own: on mtexdata
  twins the twin pixels at (37.5,24.6) and (37.8,24.3), 0.37 degree apart. Quadruple
  points are removed by default. The two diagonals of a point are ranked by whether the
  criterion connects the pair and it lies in two grains, so that joining it merges them,
  then by the criterion value, the misorientation and the position; ranking by the
  misorientation first joined a pair already in one grain at 4 of 21 such points on
  twins and 52 of 195 on forsterite. A point is split only where the chosen diagonal
  passes the criterion, so every added segment is merged away and none of zero length
  remains (those gave NaN directions, curvatures and mean directions). The two vertices
  of a split point sit a quarter of a pixel apart, each an eighth toward the cell between its two
  edges, so the joined pixels meet along a neck of a quarter pixel and the merged grain
  is a polygon the smoothing can open rather than a pinch. The four segments of a point
  are paired by their directions on the lattice, before the straightening moved them,
  so a moved point no longer leaves a grain boundary open. `'removeQuadruplePoints',false`
  keeps every quadruple point. twins at 15 degree 121 -> 95 grains, forsterite
  3102 -> 2855, alphaBetaTitanium 48609 -> 31466, areas per phase unchanged; 3-6 percent
  of the time of `calcGrains`, +0.5 s on alphaBetaTitanium with 25673 quadruple points
- Four outer boundary segments meeting in one vertex, an exact tie of the Voronoi
  decomposition on the lattice, let two cells touch in a single point: a vacated band
  cell between two grains in a one-pixel row, or a filled strip one cell thick. The
  vertex is split before the segmentation (`private/splitPinches.m`): inside the fill
  the two cells share half a pixel of boundary, elsewhere they end half a pixel apart.
  peridotite alpha 1.1 had 4 such contacts, forsterite up to 3; none are left
- A grain culled by minPixel at the rim shrank the hull the closing works on, and a
  pixel kept by the first pass could come out as a grain of its own, marked notIndexed
  and left on the outer boundary (small, 12 degree, minPixel 3). `calcGrains`
  decomposes again while minPixel culls; on forsterite minPixel 5 that is three
  decompositions. The sizing pass before the loop ran a grid decomposition of its own,
  without `splitPinches` or the alpha complex, and could cull a grain the final map
  keeps; it is gone, and with it `jcvoronoiDelaunayOnly`. `'minPixelMethod','grid'`
  remains a cheap first cull
- A hole of absent and measured notIndexed pixels became several grains, some on the
  outer boundary: `remapIFD` gives the absent cells of a hole the column of a measured
  pixel of that hole, and two cells count as neighbours when they share any face, not
  exactly one (`small('indexed')`, alpha 2.1: 4 -> 0)
- The returned map gives an absorbed notIndexed pixel its grain's phase and a NaN
  rotation, so `calcGrains` on it made every such pixel a grain (small, 5 degree:
  935 grains instead of 85). An indexed pixel without rotation is notIndexed, as in the
  EBSD constructor (#2652)
- The returned map gave a notIndexed pixel the grain of its nearest measured pixel if the
  corners of its unit cell, pulled 5% towards its centre, lay in that grain or on its
  boundary. A wedge of a second grain whose tip reaches the pixel centre runs through
  those corners, so the pixel passed with a quarter of it outside (a sixth on hex); a
  pixel inside a grain whose nearest measured pixel lies across the boundary failed. A
  notIndexed pixel now takes a grain when no boundary segment meets its pulled-in unit
  cell, from a neighbour sharing an edge or a corner that no segment separates from it.
  Every segment is tested only against the pixels of the lattice cells it passes
  (`@EBSD/absorbInteriorPixels.m`). 1C_1: 8384 pixels gained, 11926 lost, none
  changes grain; absorption 24.5 -> 4.2 s, 5-6x on the other maps
- `calcGrains` calls `calcPolygonsC`, which traces in MATLAB when the mex fails; the
  EBSD and grain2d copies of `calcPolygons` are gone. The fallback took the first loop
  as the outer one instead of the one of largest area, and `EulerCycles` returned a tour
  through a repeated vertex as one cycle. `EulerCyclesC.c` sizes its buffers from
  `I_FG`; the a64 binary is rebuilt, the w64 and mac binaries predate that fix
- The Voronoi cells of the grid decomposition come from `latticeVoronoi`, a box around
  every site clipped by the sites on the lattice slots around it, instead of the
  Fortune sweep of `jcvoronoi2`: the same faces, the outer boundary exactly on the
  lattice, 2x faster with the mex (a64 only, the MATLAB fallback elsewhere). Distances
  are counted in lattice steps shrunk by how much closer neighbouring sites actually
  are, so a distorted lattice does not lose a face: against the exact Voronoi, random
  jitter of 10-30% and trapezoids of +-20-40% lost 1-105 faces before
- `'delaunay'` only decides which cells the alpha complex fills (`alphaComplexMask`);
  all that follows is the grid decomposition, so `'straighten'` and the pinch join now
  work there and its outer boundary sits on the lattice. Same grains with
  `'straighten',false`; straightening moves 0.4-1.1% of the pixels of peridotite, all
  of them notIndexed, to another grain
- `calcGrains(mtexdata('titanium'),'minPixel',5)` failed in `geoDist`: a front of a
  single cell indexed a column vector with a row (23 of 144 runs over small, twins and
  titanium, alpha 0.5-8.1)
- A map of one row or one column failed: the least-squares lattice of `latticeModel`
  was singular across the row, so the band and dummy sites fell onto it. The basis of
  `ebsd.lattice` decides that direction
- Speed, steel 1C_1 (2.5 million pixels) on R2024b: `calcGrains` at 10 degree 52.7 ->
  30.2 s, with minPixel 5 57.2 -> 41.6 s. `geoDist` visits only the cells next to its
  front; the lattice is
  computed once per call; `alphaComplexMask` rasterises only the cells without a
  measurement ('delaunay' 2.7x faster)
- The closing with alpha filled every notIndexed region narrower than 2*alpha whatever
  it was. The parts it leaves open are now classified (`kindOfParts` in
  `spatialDecompositionGrid`): Feret^2 / area >= 5 with at least half of the boundary
  cells against grains is a crack (peridotite: the crack pieces have 30-34% of their
  boundary against notIndexed cells, the strip of plucked rim at the bottom right edge
  63%, so it is a void), contact with the raster outside the scan hull a void, a rim
  held to 85% by pixels the criterion connects a pore, the rest pockets, in that
  priority; what lies between two crack parts is a crack, since the closing cuts a crack
  where it narrows - the parts and the connected pieces of filled cells form a graph with
  contacts as edges, and pruning the leaves that are no crack part leaves the nodes
  between crack parts, so a pocket hanging off the crack by a thread of notIndexed cells
  stays a pocket (peridotite: the widening on the crack's path, 329 px, is crack; the
  pocket beside the crack joined to it around a 32 px enstatite grain is not). Each kind
  closes with a radius of its own,
  `'alphaPore'` (default inf), `'alphaPocket'` (default alpha) and `'alphaCrack'`
  (default 0), by `closedAt` with the kind's disk on the kind's cells, or by the
  circumradius on the `'delaunay'` path. The kind's closing replaces the base closing on
  the kind's cells, so a radius below alpha reopens what alpha filled: with the default
  the necks of a crack narrower than 2*alpha stay open and the crack is whole, where the
  base closing joined the grains across them (peridotite: the narrow upper stretch of
  the crack). `classifyNotIndexed` returns the kind per pixel and the parts table through
  `'kindsOnly'`; `'kinds'` replaces the kind of a part by the mode over its pixels.
  peridotite at 10 degree, minPixel 5: 575 -> 569 grains, 41 -> 35 notIndexed; the
  classification costs 0.02-0.06 s on peridotite, forsterite and 1C_1. ADR 0010
- `latticeVoronoi` takes alpha as the bound on how far a cell reaches, which the closing
  guarantees and a kind's radius does not: with `'alphaCrack',15` on peridotite the cells
  of the wall sites stopped short of the crack's midline, 14 grains had boundary loops that
  did not close and 8 polygons covered less than 90% of their pixels. The reach is now
  measured as the widest filled region after the closing, in lattice steps, and the larger
  of it and alpha is passed on. The retry of `latticeVoronoi` for open cells did not
  catch those cells, which is still open
- `calcGrains` checks that every grain's boundary closes, one `unique` over the segment
  list keyed by vertex and grain (0.17 s on the 829k segments of 1C_1), and errors with
  the first grain whose vertex is met by an odd number of segments. `check_calcGrainsCases`
  bridges a 25 pixel crack on a 150 x 60 map with `'alphaCrack',inf` and checks that every
  pixel lies in the polygon of its grain and that the polygons tile the crack away from
  the map edge; both fail without the reach fix
- Where a fill meets the map edge, the dummy sites outside the map reach into it and the
  exterior takes a V-shaped notch (synthetic 25 pixel crack: 103 pixels per end). Small
  for the fills alpha makes, visible at the mouth of a crack bridged with a large radius;
  open
- `closedAt` on a corridor of a single cell indexed a row and failed (latent; hit by
  `'alphaPocket',6` on peridotite)
- `inConvexHull` threw on a single-precision lattice (`accumarray` with a single column
  and a double fill) and its try made the whole raster count as scan, so the material
  rule outside the hull was off on such maps and `kindOfParts` indexed off the raster.
  The lattice indices and the stencil are cast to double once
- A kind's closing that cuts a notIndexed part apart leaves pieces of another kind:
  on a 1417x1674 h5oina map `'minPixel',60,'alphaCrack',15,'alphaPore',inf` left two
  holes inside one forsterite grain as notIndexed grains, cut off from a border region by
  the crack closing. The parts the closings of their kinds leave open are classified
  again until no cell changes, and what a kind's closing has filled stays filled and
  keeps its kind, so a pore filled whole whose cells then lie between two crack parts is
  not taken for crack and opened again. With `'kindsOnly'` a pixel has the kind of the
  last part it was open in, and the parts table adds each part whose kind is new. The
  two holes are pores and filled (49 grains, none notIndexed); the decomposition is the
  same on forsterite, peridotite, titanium and ferrite (hex)
- Speed and memory at large radii, on the forsterite of that h5oina map with 220k noise
  grains (R2024b). `binaryDilate` dilates a disk in eight passes over the row distance to
  the nearest cell and other offsets by runs of consecutive columns over a doubling table;
  an opening next to the outside floods only the holes it joins; `closedAt` closes the
  box around a kind's cells, widened by twice the disk, where its offsets times cells
  asked for 119.8 GB at a mouth radius of 120 px; the reach of the cells is the step
  distance of `geoDist`, which moves Voronoi vertices by at most 2e-10; `hasDir` is
  tested on the band cells alone; connected components join the runs of a column;
  `kindOfParts` takes border, Feret diameter, gap and rim of a part from its cells next
  to a cell that is not open, and pairs rim pieces only off the border, where the 48927
  pieces around a border void asked for 2.4e9 pairs and over 20 GB (now 2.7 GB at
  alpha 3.1). `calcGrains` at alpha 30 121 -> 33 s; with minPixel 5 at alpha 30 69 ->
  29 s and at alpha 120 164 -> 32 s; `'minPixel',20,'alphaCrack',20,'alphaPore',50`
  105 -> 28 s; `'minPixel',60,'alphaCrack',15,'alphaPore',inf` 25-28 -> 16-18 s.
  `splitPinches` finds the four segments of every pinch once and appends the
  joins after the loop: 2778 pinches at alpha 3.1 68 -> 0.28 s, 1C_1 without a pinch
  0.4 s. Same grains and kinds on forsterite, peridotite, twins, copper, titanium and
  ferrite (hex)
- In deformed material a threshold low enough for the subgrain walls draws inner
  boundaries that stop inside a grain, and the grain stays whole. `'closeInnerBoundary'`
  (`private/closeInnerBoundary.m`) continues every such end along the cell edges to the
  next boundary by the cheapest path. An edge costs less the more its misorientation
  exceeds the mean of the edges opposite it in its two cells, relative to the smallest
  misorientation of an inner boundary, falling with the square of that, and up to three
  times more against the direction of the last six edges of the boundary, so a closing
  follows a line of raised misorientation and continues the boundary's course. The
  search of an end is bounded by its cheapest target so far (1.64 -> 0.27 million states
  on the EMSphinx austenite). The parts a closing cuts apart become grains where inner
  boundary and closing edges, counted by the same measure, make up at least the given
  share of the boundary between them, default 0.4. The closing runs once after the
  minPixel loop, and a part below minPixel stays with its neighbour. Where two inner
  boundaries run parallel one pixel apart, an end whose closing would cut off less than
  minPixel cells takes it for its own boundary and searches again. 24 synthetic subgrain
  maps of 256 x 256 at 1.5 degree, minPixel 10, panoptic quality against the true cells:
  0.816 (smooth) and 0.828 (terraced bending), 0.513 and 0.479 without closing; EMSphinx
  austenite at 1.5 degree, minPixel 10: 2742 grains in 8.0 s, 916 in 3.2 s without
- `gbcVariational`, `calcGrains(ebsd,'variational',delta)`, finds the grains as the
  minimiser of boundary length plus min((s/delta)^2,1/share) over the uncut pixel
  pairs, s the orientation jump of a pair, `'share'` within (0.5,1], default 0.6. The
  jumps are taken in specimen coordinates, so a pixel's stored symmetric equivalent does
  not matter; every pair first loses the slope the parallel pairs on the adjacent grid
  lines predict, so a bent grain is not cut into terraces; consecutive jumps along a grid
  line that turn the same way and hold 0.9 of their sum count once, on the middle pair,
  so a boundary smeared over two or three pixels is one boundary; a pair on a ridge of
  the misorientation counts with twice its excess. After the minimisation (merging,
  minimal cuts, moves of parts between neighbouring grains, each lowering E) a strong
  boundary that ends within a grain is traced along the ridge to the next boundary where
  that lowers E. Square and hexagonal grids; the criterion handles minPixel itself, a
  smaller region joins the neighbour with the least mean jump across their contact.
  19 benchmark maps, pixel PQ at the best angle: 0.8715 against 0.809 for `'angle'` with
  `'closeInnerBoundary'`, 0.915/0.965/0.960 on the maps with boundaries smeared over a
  mixed pixel band, the subgrain maps S1 and S2 up to 0.10 behind; EMSphinx region
  [40 30 80 60] at 1.5 degree, minPixel 10: 79 grains. `check_calcGrainsCases` checks
  three stripes whose steps are smeared below delta on both grids
- `gbcFMC` clustered the whole phase whatever pairs it was handed, so the rim test of the
  notIndexed kinds ran it on all pixels four times per `calcGrains`, each with a verbose
  report. The hierarchy spans the pixels the pairs reach, the rim test runs it quietly:
  `calcGrains(ebsd,'fmc',1.5,'minPixel',10)` on the EMSphinx austenite, 1895 grains in
  46 s instead of 127 s, the doc zoom 55 and 107 grains at 0.5 and 1.5 as before
- `calcGrains` errors with `'calcGrains:noIndexed'` when no indexed pixel is left to
  segment, e.g. when every grain was below minPixel
- Three `'incompatible sizes'` or index errors on a single cell, all MATLAB scalar
  indexing giving a row or a 0x0 empty: `absorbInteriorPixels` with one pixel left
  without a grain, `spatialDecompositionGrid` with a single corridor cell closed at a
  smaller radius (`'mcl'` on T1_noisy_noise15), `closeInnerBoundary` with a grain of a
  single closed or inner-boundary face (T1_noisy_base at 0.5 degree)
- `calcGrains` gave different grains for different numbers of threads: the least squares
  lattice fit of `latticeModel` differs in its last digits with `maxNumCompThreads`, the
  Voronoi vertices took that over and `'closeInnerBoundary'` decided between paths of equal
  cost by it (twins at 0.5 degree: 3107 to 3111 grains on 1 to 16 threads). The fit is
  rounded to 1e-7 pixel
- Distorted maps: `assignGridIndex` put the drift of a zigzag hex scan into the wrong
  lattice coordinate (titanium stretched by 5 %: 49 pairs of pixels on one slot, 164 open
  cells), so `calcGrains` stopped with "the boundary of grain N does not close";
  `jcvx_welder_add` welds a point to the oldest vertex within epsilon, where a newer
  vertex could split the corner of the cells around it (forsterite stretched by 1 %: 10
  open cells, now 0; `latticeVoronoi_mex.mexa64` rebuilt, undistorted maps bit-identical);
  `absorbInteriorPixels` counts the raster cells of a segment from a pixel beside it rather
  than from the lattice basis, which on twins stretched by 2 % lay up to 3 cells off and
  raised "Replication factors must be nonnegative integer-valued"
- `'closeInnerBoundary'` searches the face opposite a free face among cells of the same
  face count: on maps of 3.1 and 4.5 million pixels, one thread, 78.2 -> 72.1 s and
  116.8 -> 109.5 s, peak memory 7.8 -> 5.6 GB and 10.9 -> 7.4 GB, same grains
- `classifyNotIndexed` with minPixel culls the grains below it first, as `calcGrains`
  does, so the kinds are those of the map `calcGrains` decomposes (forsterite at 10
  degree, minPixel 5: a white bar reported as a pore that `calcGrains` left open is a
  pocket)
- `calcParent2Child` fits the orientation relationship to the best half of the child to
  child misorientations, `'quantile'` 0.5. At 0.9 the trimmed set holds pairs no
  relationship explains wherever fewer than 90 % fit - 48 to 58 % lie within 3 degree on
  four measured pairs of a hot and a transformed map - and they move the minimum of the
  objective: 1.6 degree off the relationship of the true parents on Collins et al.'s
  SA-540, 2.9 degree on Taylor et al.'s continuous cooling bainite, and 25 degree on their
  AerMet 100, into a basin whose variants spread evenly over the misorientation space. At
  0.5 the fits lie 0.15 to 0.37 degree from the measured relationships and move by tenths
  of a degree between 0.4 and 0.7; martensite moves by 0.6 degree, and on alphaBetaTitanium
  the fit lies 0.33 degree from the relationship of the retained beta.
  `docs/adr/0005-parent-to-child-fit.md`, Choosing the quantile
- the global scan of `calcParent2Child` keeps grid candidates next to the starting
  relationship and refines the best two candidates on all the data before choosing, so it
  finds basins closer than its 4 degree grid: on `mtexdata martensite` at 0.5 a misfit of
  1.31 instead of 1.59 degree, 3.8 degree from Kurdjumov-Sachs, and on Taylor et al.'s
  bainite 0.15 instead of 0.87 degree from the measured relationship. The global fit
  takes 1.4 to 1.7 times as long
- `calcParent2Child` turns every misorientation to its equivalent nearest the identity and
  compares it, in the global scan as well, only with the conjugates of the forms of the
  variants near the identity, about 1000 of 13248 copies for cubic phases. The nearest
  copy gives the vote for the relationship, and a local fit returns its misfit instead of
  the function calling itself. On 33016 pairs of `mtexdata martensite` 2.4 instead of
  10.9 s (2 threads) with the same relationship, on 104628 of alphaBetaTitanium 1.6
  instead of 4.1 s, 0.07 degree away at a misfit of 0.574 instead of 0.579 degree

### Parent Grain Reconstruction

- `calcParentFromNeighborEnergy` transforms the child grains of a `parentGrainReconstructor` in
  one call. Every child grain takes one of its variants as parent orientation P_i such
  that E = sum l_ij (1 - exp(-w(P_i,P_j)^2 / sigma^2)) over the common boundaries is
  small, l_ij the boundary length, w the misorientation angle of the two parent
  orientations and sigma the option `tolerance` (5 degree). E is minimised by mean field
  annealing in which the neighbours of a grain support the candidates they agree with, the
  option `depth` adds chains of further grains. No host orientation and no families enter, so
  the parent may turn slowly within a parent grain. The grains take the parent field, the mean parent
  orientation along their agreeing boundaries, or with the flag `variant` P_i itself;
  with the option `twin` a boundary between a parent orientation and its twin agrees by a
  quarter along the trace of the twin plane, where the normal of the plane is the mean of
  what the two candidates give, so the result does not depend on the order of the grains.
  `job.grains.prop.agreement` is the share of the boundary of a grain that agrees with
  its parent orientation. On `mtexdata martensite` (7173 child grains at 3 degree, OR
  fitted from Kurdjumov-Sachs, 4 threads) it takes 1.9 s and `calcGrains` at 5 degree on
  `calcParentEBSD` gives 197 parent grains without a merge, 208 with the flag `variant`,
  and 208 in 4.0 s with `'twin',CSL(3,csParent)`. Doc page MaParentGrainReconstruction
- `calcParentFromRegionEnergy` partitions the child grains into families, connected
  regions with one host orientation each, by minimising E1 = sum_i a_i f_k(d_i) + lambda L,
  a_i the area of child grain i, d_i its misfit to the nearest of the host and its twins,
  f_k(d) = min((max(d - 2 degree k,0) / (2 degree k))^2, cap) with `cap` 6.25, so the
  misfit is capped at 7 degree for k = 1, L the length of the boundary between families
  in steps of the map on `job.grains` as given, and lambda the option `boundaryCost`
  (default 8). The families come from a greedy cover of the child grains whose
  proposals each expand by a minimum cut over their flood, followed by rounds of host
  re-proposal, splits and expansions. The scale k is the area weighted median misfit,
  over 1.6 degree, of the child grains of the parents holding three packets or more
  (three variants where the OR has no packets); the energy is minimised again at the
  measured k until k moves by less than 0.03, at most four times, and k stays at 1 or
  above. With the option `twin`, any misorientation of the parent, every child grain then
  takes the host or a twin of its family by minimising E2, in which a host-twin boundary
  along the trace of a twin plane inclined by 25 degree or more to the section costs
  `traceWeight` lambda (default 1/32). Every child grain is transformed to its member of
  the host, with the flag `localHost` to the host as the grains of the family around it
  see it. Measured parent grains take part with their own orientation as the only
  candidate (`'retained',false` leaves them out): on a map with about half retained fcc
  the bcc grains whose parent agrees within 5 degree with the retained neighbour they are
  in the OR with cover 87.6 % of their area instead of 27.5 %. The result is in
  `job.familyId`, `job.familyHost`, `job.familyScale`, `job.familyTwin`,
  `job.grains.twinId` and the hidden `job.familyModel`. Doc page MaParentGrainRegion
- `calcParentFromRegionEnergy` and `calcParentFromNeighborEnergy` set misindexed parent
  grains to notIndexed: measured parent grains without a neighbouring parent grain that no
  neighbouring child grain fits within 5 degree under the OR, directly or as a twin. They
  are notIndexed in `job.grains` and in the parent map of `calcParentEBSD`; `job.revert`
  restores them
- `calcParentEBSD` gives a notIndexed pixel without a grain that lies inside a merged grain
  the id, the phase and the mean orientation of this grain, and no fit, as it does for the
  notIndexed pixels inside a child grain. On `mtexdata martensite` these are 58875 pixels on
  former boundaries between child grains; 11110 stay blank on the outlines of the parent
  grains. Without a merge the parent map is unchanged
- `mergeSimilar` takes the options `minPixel` and `alpha`: child grains that end up in a
  merged grain of fewer than `minPixel` pixels are removed from the job, their pixels become
  notIndexed, and the neighbouring grains grow over them by up to `alpha` pixels from each
  side before they are merged, so a parent grain cut in two by a scratch becomes one grain.
  Without `minPixel` the merge is unchanged. Doc page MaParentGrainReconstruction
- `calcTwinPixels`, after either energy with the option `twin`, refines the choice between
  a parent orientation and its twins pixel by pixel (`private/minimizePixels.m`). After
  `calcParentFromNeighborEnergy` the grains whose parent orientations agree or are twins
  of one host form a region; from its largest grain outwards every grain takes its member,
  the host or one of its twins, and its own host, its parent orientation turned back from
  its member, so the host follows the parent where it turns within a region. Every pixel
  then takes a member of the host of its grain by its own misfit, which costs nothing up
  to 2 degree times the option `scale` (default 1), and a boundary between host and twin
  is cheap along the trace of the twin plane, through child grains too. `minimizePixels`
  takes the members and the hosts by child grain. A child grain whose pixels take
  different members is cut along them: the pieces replace it in `job.grains`,
  `job.grainsPrior` and `job.ebsdPrior` with new ids, each with one parent orientation, so
  `calcVariants`, `mergeSimilar` and `calcParentEBSD` agree, and `job.familyId`,
  `job.familyHost` and `job.grains.twinId` hold the families. `job.revert` does not join
  the pieces. The outlines of all grains are drawn anew, with the option `alpha` of
  `calcGrains`. Parent grains follow from `calcGrains` on the parent map, from
  `calcParentGrainsPixel` or from `mergeSimilar`. The step needs EBSD on a square or
  hexagonal grid and runs before `mergeSimilar`. Share of the scored pixels
  within 5 degree of the true parent with and without the step: 82.5 and 81.2 % on five
  measured parent and child pairs, 91.4 and 90.0 % on 21 in situ frames with retained
  austenite, 0.2 points lower in the mean on ten maps with the austenite hidden; at
  `scale` 1.5 and 2 the frames gain 1.6 points and the hidden maps lose 0.5 and 0.7, so
  the step is a call of its own. On `mtexdata martensite` with the child grains of the doc
  page (15873 grains, no retained austenite, 4 threads) it adds 9 s to 13 s and moves 2.4
  % of the pixels between host and twin. A boundary between two grains of a region whose
  hosts differ by more than the tolerance costs nothing: a region may hold two parents of
  nearly the same orientation, and their boundary to a third is not a twin boundary
- `calcEnergyReliability`, after `calcParentFromRegionEnergy` and before `calcTwinPixels`,
  which clears `job.familyModel`, gives every child grain in `job.grainsPrior` the
  probability `familyProbability` that its parent orientation is right up to a twin of
  its family, from a logistic model of three margins of E1 and E2 (`moveMargin`,
  `boundaryMargin`, `domainMargin`, also stored) fitted on simulated maps, and flags
  possible twins put on the host. On `mtexdata martensite` it agrees with the research
  implementation to 2.9e-12 on the same regions and takes 3.3 s
- `calcParentGrainsPixel` returns the parent grains after `calcTwinPixels`: every pixel
  takes the orientation of its member, so `calcGrains` cuts exactly where the member
  changes; pixels fitting the OR worse than `maxFit` (3.5 degree) or without orientation
  are notIndexed and filled and straightened through (angle 1 degree, minPixel 10, alpha
  12, every other option passed on). `grains.familyId` and `grains.twinId` come from the
  majority of their pixels; `calcParentEBSD` writes `familyId` and `twinId` per pixel
- `mergeSimilar` without a threshold merges, after an energy, the neighbouring grains of
  one family and one member of its host into the host and twin domains, by
  `job.familyId` and `job.grains.twinId`; with a threshold, or without families, it merges
  by misorientation. A merged grain takes the family and twin id of its largest grain, in
  `mergeInclusions` of the host, and `revert` clears the family fields
- `calcGBVotes` with `'reconsiderAll'` re-decided every grain at once and fell into a
  two-cycle of about 160 grains on `mtexdata martensite`. Grains change in rounds of
  non-neighbouring grains, each to the variant that agrees with the current parent
  orientations of its neighbours along the longest boundary, until no grain gains, which
  lowers E = sum l_ij (1 - p_ij) by the accepted gains every round. martensite: E 15099 ->
  13032 in 9 rounds instead of an alternation at 13503/13566, 296 parent grains after
  `mergeSimilar` instead of 311, 0.8 instead of 1.3 s
- `calcParent2Child` on a job with transformed child grains refits the OR to the
  misorientations between the certain child grains, those that fit no neighbouring parent
  grain about as well as a twin, and the mean parent orientation of their parent grain,
  in turn with these means; with fewer than `minCertain` (100) `job.p2c` stays. It shows
  a progress counter during the global scan and prints no header lines
- `calcVariantId` compares in blocks of 2000 child orientations instead of one matrix of
  576 columns per pixel (14 GB for 3 million pixels); with `calcParentGrainsPixel` on two
  maps of 3.1 and 4.5 million pixels the peak memory falls from 24.4 to 6.8 GB and from
  35.1 to 8.4 GB
- The close candidates of neighbouring child grains come from `closeCandidatesC`, the
  largest |dot| of the fits from `pageMaxC`, and an expansion move of the pixel step from
  `expansionMoveC` (Boykov-Kolmogorov, per family), each with a MATLAB fallback that gives
  the same bits up to ties between cuts of equal cost. With one
  thread the neighbour energy is 6 to 8 times faster, the region energy up to 2 times,
  `minimizePixels` 4 to 5 times

### Grain Boundaries

- `smoothBoundary` simplified, refined and then averaged, so a straight boundary moved
  half a pixel into a grain (mtexdata small) and its directions kept the grid. It now
  runs `iter` Taubin pairs (default 20) with every vertex of a pixel edge held in the
  cell of the pixel centres around it, shrunk by d/20, then a Douglas-Peucker at d/10
  that keeps a vertex whose removal would bring a pixel centre closer than d/20 or onto
  the other side (de Berg, van Kreveld, Schirra 1995). Chosen on the 86 instances of the
  grain benchmark T1: position error 0.145 d, direction error 9.2 degree, 1.36 percent of
  pixels on the wrong side, against 0.190 d, 10.7 degree and 1.77 percent before. The
  refine step and `'moveTriplePoints'` are gone; loose ends stay fixed. `grainBoundary`
  records the `pixelDist` the constraint needs; grains without it hold their junctions
  only. The simplification runs on all chains at once: 4-6x faster, on 1C_1
  `smoothBoundary(grains,5)` 18.2 -> 4.8 s
- The outer boundary is smoothed too; its junctions and the vertices on its convex hull,
  on a hexagonal grid only the corners of the hull, stay fixed unless `'moveOuterBoundary'`
  is given
- A Taubin pair scales the shape of a loop of n vertices, the Laplacian mode
  k = 1-cos(2*pi/n), by (1-lambda*k)(1-mu*k), below one until n = 14, so 20 pairs took
  a single-pixel grain to a tenth of its area, forsterite's median grain lost 39 percent
  and one grain collapsed. `smoothBoundary` gives every grain its measured area back
  after the filter: five steps along the gradient of its shoelace area by what the
  linearised area asks for, each at most a quarter pixel and followed by the cell
  projection - a coupled least-squares step blows up in clusters of single-pixel grains,
  the per-grain step does not. `simplifyBoundary` keeps every vertex of a grain of fewer
  than 14, since at d/10 it cut three pixels joined at corners from 12 vertices to 4.
  On twins and forsterite every grain ends within 7 percent of its measured area and
  the median within 0.5; the two twin pixels of mtexdata twins joined at a corner smooth
  to a lens of two pixels, three such pixels to a thick C
- `grainBoundary/refine` resampled each chain at equal arc length and cut the corners
  `simplify` had kept (twins, Mg-Mg boundary 848.25 -> 822.99). Each segment is split
  into round(L/delta) equal pieces, which keeps vertices, length and areas (#2641); a
  single segment too short to split no longer fails
- `merge` left `grainId(:,1)` on the right of chains it joined: `order` reversed F of
  the minority without swapping the grains. `merge` sorts the boundary columns as the
  constructor does before ordering (#2651)
- `grainBoundary/order` took the sense of a chain from the side test of its first
  segment. A straightened segment of a third of a pixel can have both its pixels on one
  side, and as the first segment it reversed the whole chain (forsterite: 96 segments in
  18 chains). The sense is the side test summed over all segments of the chain, weighted
  by length, on the vertices before straightening, where every segment lies on the
  bisector of its two pixels: `straightenInFill` returns them, `calcGrains` keeps them in
  step through `calcBoundary` and `removeQuadruplePoints`, as pymtex does. small, twins,
  forsterite and peridotite at alpha 10 have no reversed inner segment
- Every boundary filter gets the `project` argument of the interface;
  `grain3d/smoothBoundary` passes the identity, and the `nargin` guards in the laplace,
  curvature and huber filters are gone
- `dynProp/cat` failed on a list of empty objects only, such as the inner boundaries of
  grains without any
- `selectByGrainId` returned `pairId` and `ind` in the segment order before `flip`
  restored the walk order, so a grain-pair label or a per-segment weight landed on
  another segment (a Ti twin map: 538 of 5241 segments with an unsupported twin label).
  `flip` returns the permutation of `order` as a second output, and both are permuted
  with it; `ind` is now the indices of the selected segments in the returned order, not
  a logical mask. `check_boundaryChains` section 15 (#2654)

### EBSD Maps

- `fill` and `smooth` treat a pixel missing from the variable as a notIndexed one: every
  pixel without orientation and every empty lattice site inside the convex hull of the
  indexed pixels is filled, from the nearest measured pixel of its grain when grains or a
  `grainId` are given. A pixel a boundary passes through, and the pixels of notIndexed
  grains, stay notIndexed. `fill(ebsd,mask)` and `smooth(...,'fill',mask)` restrict the
  filling; `'extrapolate'` and `fill(...,'gridify')` are gone (`fill(ebsd).gridify`)
- The nearest measured pixel of `fill` and `findByLocation` comes from `knnsearch`, or
  from `scatteredInterpolant` without the Statistics and Machine Learning Toolbox
  (`private/nearestId`)
- `l1TVFilter` smooths all grains of a map at once by block conjugate gradients with
  safeguarded Anderson extrapolation, the history kept in a ring of four columns:
  ferrite 16.8 -> 4.1 s, forsterite 34.4 -> 19.5 s
- `l1TVFilter` reports the share of converged grains as progress. A pixel without
  orientation that is not filled can be cut off by the threshold into a block without
  data, where the incomplete Cholesky of the reweighted system failed; the
  preconditioner is shifted by 1e-9 of its largest diagonal entry, the conjugate
  gradient still solves the unshifted system
- `findByLocation` returns one index per coordinate, 0 outside the map, through
  `pos2ind` on gridded maps; `EBSDhex/pos2ind` returned wrong cells on offset -1 grids
- `ebsd('id',gB.ebsdId)` and `ebsd(I)` with a matrix I return a plain `EBSD` on a
  gridded map, as a logical or a vector index already did. `EBSD/subSet` keeps the
  `EBSDsquare`/`EBSD3square` class only when every subscript varies along its own
  dimension, `ebsd(rows,cols)` or `ebsd(rows,cols,slices)` with any stride;
  `.orientations` of an id selection keeps the shape of the id matrix
- `calcGND` rotates and fits the dislocation systems in blocks of 1e4 pixels, on maps and
  volumes, and no longer runs out of memory on large maps (#1923). With the 52 systems of
  bcc the fit took 43 KB per pixel, 32 GB at about 0.8 million pixels; a map of 250000
  pixels peaks at 0.45 GB. `gnd` and `rho` are the same up to rounding
- `fillByGrainId` failed reading `unitCell` as a matrix; it is a `vector3d`
- `EBSD3/plot` and `grain3d/plot` accept `'ipfx'`, `'ipfy'` and `'ipfz'`, each phase in
  its own key, and `EBSD3/plot` honours `'ipfDirection'`
- `EBSD3square/spatialProfile` failed to parse (unmatched brackets)
- `scaleBar` measured the map along data x and y and placed itself in a z plane, so a map
  seen along x - the slice of a 3d EBSD map with normal X - had zero width and every axes
  listener threw "Specified value (0 m) is too small", with `'micronbar','off'` too. The
  bar is laid out in screen coordinates - east, north and towards the viewer, read from
  the camera - and rotated back to data coordinates; the label and the frame pictogram are
  sized in pixels. A section seen face on, whatever its normal, draws the bar in its own
  plane. The bar remembers the map normal of the plotting convention it was created with
  and hides itself while the camera is off it. Next to the frame indicator the bar is the
  largest round length no wider than it, at most 10% of the map

### Spherical and Orientation Functions

- `volume(odf,c,r)` at a radius where `equispacedSO3Grid` builds the full region
  (above pi/2/multiplicityZ) returned the ball about the previous center: the grid cache
  compared frames, resolution and radius but not the center, so for the centers of
  `calcComponents` all but the first got the first one's value (cube with specimen
  symmetry mmm at 45 degree, after the vertex of the region: 0.8841 for 0.5998). The
  cache is keyed by the center too
- `volume` of a function with grain exchange failed with "Requested 24x39229x4608x24
  (775.8GB) array": it compared every grid point with every symmetric copy of the
  antipodal center through the symmetry reduced `angle`, which reduces once more. It
  takes the reduced angle to the center
- `fibreVolume(odf,h,r,radius)` left out the specimen copies of r and capped the result
  at 1: the beta fibre of the OrientationFibre page with specimen symmetry mmm held 7.26
  percent within 5 degree for 34.3 in the union of its tubes, which a uniform texture
  alone fills to 22.8 percent. The tube about h||r is integrated over the cap about r
  and the turns about h, every point divided among the tubes of the symmetric pairs
  (h',r') that hold it; the pairs fall into classes under the rotations of the
  function, one tube integrated per class: (h,r) and (-h,r) where -h is no rotated copy
  of h, and the mirror images of h in a group like mm2 (pymtex #7)
- the fibre h||r is that of every pair of an image of h under the crystal point group
  and of r under the specimen point group, the improper elements included, as
  `symmetrise(h)` and `fibreVolume` take them; `fibre/angle` with crystal symmetry
  alone or with both left out the improper elements of the specimen group (432 with
  mmm: the orientation turning h onto -r 17.75 degree off the fibre, inside its tube).
  It takes the closest pair of both orbits, from the chord, in one loop for every case
- `symmetrise(f,'unique')` of a fibre failed with "Index exceeds the number of array
  elements" for a general h in a Laue group, and `multiplicity(f)` with it:
  `vector3d/symmetrise` added -v to the images of the rotations but its third output
  indexed the rotations only. The third output holds -s for those. `fibre/symmetrise`
  applied an improper element to the orientations; it turns an improper image into a
  rotation (-s followed by a half turn about an axis normal to s*h), so that an arc
  keeps its length, and counts (h,r) and (-h,-r) as one fibre: 48 for (124)||z in
  m-3m, 192 with specimen symmetry mmm. The inversion flags of a derived Laue or proper
  group are logical, as this needs for `cs.Laue`
- `fibre/angle` of a list of orientations with crystal and specimen symmetry returned
  one angle for all, the least over every symmetric copy of every orientation: the
  minimum ran over the flattened list. It runs over the copies of each orientation
- `radon` of an `SO3FunCBF` took the specimen direction as given: `vector3d(0.3,0.5,0.8)`,
  of length 0.99, gave pole densities up to 27 for a fibre density of mean 1. It is
  normalised, as the crystal direction already was
- `orientation/calcVoronoi` projected by both symmetries but took the neighbours across the
  boundary from the crystal symmetry only, and ignored grain exchange. The volumes of
  `calcVoronoiVolume` summed to 4.03 times the fundamental region for 432 with specimen
  symmetry 222, to 33.4 times for 432 with 432, now to 1.000. `SO3FunMLS` weights its nodes
  with them, below 10000 nodes `SO3FunHarmonic.interpolate` does too and
  `SO3FunRBF.interpolate` estimates the mean from them. 1000 nodes of a smooth function
  with 432 and 222 are interpolated with an rms error of 5.2e-4 for 1.2e-3 by
  `SO3FunHarmonic` and 1.07e-4 for 1.61e-4 by `SO3FunMLS`
- The cloud of neighbours widens until it reaches twice as far as the farthest vertex of a
  cell. The fixed 45 degree was too short for few nodes: without any symmetry the volumes of
  100 random orientations were off by up to 30 percent. Random nodes keep their volumes
  otherwise, to 1e-13
- Tetrahedra with all corners in a plane are dropped in both `calcVoronoi`. The mean of
  their corners stood in for a vertex, so the volumes of 60 random rotations and of their
  inverses differed by up to 21 percent, and in a cluster of 0.3 degree they were 17 percent
  too large. A node on a corner of the fundamental region could get the volume about
  another of its equivalents
- The third output of `quaternion/calcVoronoi`, the edges, joined the wrong vertices, 784 of
  1286 for 60 random rotations, since a vertex was on a random one of its two lifts
- Products, inverses and powers of a `quadratureSO3Grid` kept the class of the grid, and
  `eval` of an `SO3FunHarmonic` or a harmonic vector field takes the values at the nodes for
  that class: `F.eval(R.*x)` was `F.eval(x)`. They are plain orientations now.
  `SO3FunHarmonic.quadrature` of such a function ignored the rotation or the inversion, and
  so did `SO3FunHarmonic(rotate(f,R))` and `SO3FunHarmonic(inv(f))` of an `SO3FunHandle`
  `f` that evaluates a harmonic function. For 200 random radial components of
  20 degree halfwidth and symmetry 432 the rms error was 1.0 to 1.2 times the standard
  deviation of the function, now 3e-6 times
- `S2FunMLS` and `SO3FunMLS` were the same algorithm written twice, and a fix reached
  one of them at a time. Both derive from `tools/math_tools/@MLSFun` now and supply
  their domain through hidden hooks: dimension, basis, local coordinates, grids.
  Differences without a domain reason are aligned: `S2FunMLS` gains the value
  shortcuts of `SO3FunMLS` (`.*`, `./`, `max` of two functions on the same nodes act
  on the node values, `max(F)` is the largest node value, `sum(F,d)` sums a vector
  valued function), the baseline amplification of `SO3FunMLS` honours `antipodal`,
  `compute_delta` targets `nn` neighbours on both, and `guess_nn` probes an
  equispaced grid on both. `info.geometryScore`, a diagnostic no solver read, and
  the unused `reg_auxgrid` are gone
- `SO3FunMLS` with `'centered',false` and an odd degree returned wrong values: max
  error 2.56 for a smooth function on 1500 random nodes, 8.0e-3 centered. The sign of
  a unit quaternion entered the odd basis, and it is fixed only relative to a center.
  An odd degree switches to centered coordinates on both classes now
- a range search whose neighbourhood sizes differ by more than a factor two crashed
  ("left and right sides have a different number of elements") whenever a size group
  held one neighbourhood, since `repelem` of a scalar returns a row.
  `solve_lsq_book_varsize` is gone, every neighbourhood goes through
  `solve_lsq_book_constsize`
- an antipodal `S2FunMLS` searched its nodes, not their antipodes: `vector3d/find`
  doubled the points to [v;-v] but kept the KD tree of v. For nodes on the upper
  hemisphere a center on the lower one got neighbours 0.77 to 0.90 rad away instead of
  0.075. The tree is built on [v;-v] for antipodal nodes, and `find` uses a stored
  tree only when it holds exactly the points searched
- `'subsample'` on SO(3) chose its subsets among neighbours that were not projected
  next to their center, so a crystal symmetry scrambled them: error 0.71 against
  0.016 without subsampling for 432, and 0.036 now
- `S2FunMLS.approximate(@(v) ...)` failed reading a symmetry of the handle, and
  `[S2FunMLS; S2FunHandle]` failed because `S2FunHandle` had no `cat`. `S2FunMLS`
  carries no symmetry any more, its frame is the one of the nodes; the options
  `'symmetry'`, `'cs'`, `'s'`, `'ss'` are gone there. `SO3FunMLS` takes symmetries
  positionally like the other `SO3Fun` constructors, `'cs'` and `'ss'` alias
  `'SRight'` and `'SLeft'`, and they are applied to the nodes before the Voronoi
  volumes and the duplicate check
- `S2FunMLS` of crystal directions failed ("Arrays have incompatible sizes"), and
  without the smooth support radius it merged symmetrically equivalent nodes and
  averaged their values: 281 of 812 nodes left, error 5.0 for `v.z`. The nodes are
  stored as `vector3d` in the crystal frame now. `vector3d/find` searches without
  symmetry and measured with it; its distances of `Miller` are the plain ones now, and
  k > 1 with two outputs works
- `max` of two `SO3FunMLS` on the same nodes failed with an unassigned output
- an antipodal `SO3FunMLS`, i.e. a misorientation function with grain exchange
  symmetry, gave wrong values for every symmetry, relative errors 0.11, 0.17 and 0.049
  for 1/1, 222/222 and 432/432 where the same data without the flag gives 0.032,
  1.5e-3 and 2.4e-5. The projection of a neighbour next to its center knows no
  inversion, and the fold of the specimen symmetry left the flag on unequal symmetries.
  `eval` adds the inverted nodes as nodes of their own now, as `orientation/find`
  already does for its search: 0.012, 1.2e-3 and 1.8e-5
- `orientation/find` took the k nearest from k times the number of symmetric copies as
  candidates, and held them for all queries at once: an antipodal 432/432
  `SO3FunMLS` of 1500 nodes at degree 4 exceeded 12 GB and was ended by the
  out-of-memory killer. Two copies of one point are at least one rotation of the group
  apart, so it asks for k candidates now and doubles them for the queries with fewer than
  k distinct ones, in batches of about 2 GB that share one KD tree. That case takes 9 s
  and peaks at 2.3 GB, the plain 432/432 construction 3.7 s instead of 200 s, one with
  symmetry 432 and 3000 nodes 1.2 s instead of 5.8 s; indices and distances are the
  same. A single query point with a symmetry failed ("logical indices contain
  a true value outside of the array bounds") and works now
- MLS evaluation builds its local systems only from the KNN candidates that carry a
  positive weight. With the smooth support radius about a third of the fetched candidates
  lie outside every support. Default options, 50000 points on S2: 2.99 to 2.55 s, 10000
  on SO(3): 2.43 to 2.03 s, values equal to 2e-14
- MLS evaluation solves its local systems in blocks of about 32 MB that stay in the
  cache (`private/evalLocal.m`), centers with neighborhoods of similar size together, and
  the solver computes eigenvalues only where the estimated condition is near the cap. One
  thread, degree 4: 10000 nodes and 20000 points on S2 1.90 to 0.86 s, 5000 and 5000 on
  SO(3) 2.01 to 1.09 s. Values equal to 1e-13, and to 5e-10 for nodes within 1e-3 rad of
  a great circle, where one rounding error in the nodes moves them by 3e-10
- `vector3d/find` with a radius returned for axes a distance matrix with twice as many
  columns as points, the second half empty
- an MLS function of degree 0 with range search returned 0 at a center without a node
  within `delta`. Such a center takes a minimal KNN neighborhood now and the
  `rangeTooFew` warning is issued, as at higher degrees
- the MLS option `'distance'` is gone. It was stored and never passed to the
  neighbor search, which ranks by angle
- `fibre.alpha` and `fibre.tau` ran between ends that share no direction:
  `byMiller([111],[110])` picked a copy of [110] in (111) that (001)[110] does not share,
  so the geodesic turned about [0 -8 -11] over 102 degrees (alpha), and about [12 5 12]
  (tau). alpha runs from (001)[1-10] to (111)[1-10] about [1-10] || RD, tau from
  (001)[110] to (110)[00-1] about [-110] || TD (found by the Python port)
- `fibre/symmetrise` built its images with plain rotations and dropped both symmetries,
  so `plotPDF(f.symmetrise,h)` failed with mismatching symmetries and groups with improper
  elements warned on every call. The images get the symmetries back
- `fibre.fit(odf)` failed in a NaN filter meant for orientations (#2648)
- `eval` of an array of `S1FunHarmonic` sized the NFFT plan by `length(fhat)`, the larger
  of bandwidth and number of functions; it is `size(fhat,1)`
- `round2Miller` honours `maxHKL` for n2 of misorientations and uvw of orientations,
  where indices up to 12 were returned; the named orientation relationships are
  unchanged. `rotation.fit` errors when the vectors come as four arguments instead of
  two lists, where the second pair was ignored, and its `'kabsch'` method is right for
  fewer than three vectors
- `conv` of two `SO3FunRBF` multiplied the centers without averaging over the symmetry
  the two functions share, lost the outer symmetries if both are specimen symmetries, and
  dropped negative weights with the small ones (#2585, item 1). For a unimodal ODF of 20
  degree halfwidth, m-3m with specimen symmetry mmm, `calcMDF` was off by 91 percent of its
  maximum, `calcMIndex` gave 0.214 for 0.057, and the error of `conv(odf,inv(odf))` was 24
  times the maximum. They agree with the harmonic route to 3e-7 now. `calcMDF` of an ODF
  without specimen symmetry was right, and so were functions of more than 100 centers
  each, which are convolved by their Fourier coefficients
- `inv` of a uniform `SO3FunRBF` exchanges the symmetries, so `calcMDF` and `calcMIndex`
  of a uniform ODF run; they stopped with a frame mismatch
- The halfwidth of an `SO3Kernel` that never falls to half its maximum is 180 degree, as
  for `S2Kernel`. It was 0, and an `SO3FunRBF` with such a kernel, e.g.
  `SO3AbelPoissonKernel(0.1)`, evaluated to 0 everywhere (#2585, item 8)
- `r.^n` used `*` in place of `.*`: it stopped for a list of rotations and gave wrong ones
  for a square matrix of them. `-1*r` inverts every rotation of the list; a single
  rotation came back unchanged and a list as the inversion alone
- `angle` of `S2VectorField` and `S2VectorFieldTri` took the arccos of the inner product,
  which is the angle for unit vectors only: 0.02 degree for 41.5 in one direction of a
  harmonic field. It is computed from the vectors, returns an `S2FunHandle` for a harmonic
  field in place of an `S2FunHarmonic`, and works for `S2VectorFieldHandle`
- `S2VectorFieldTri`: `times`, and `dot` and `cross` with a field, read undefined
  variables, `plus` did with a direction or a field that is not triangulated
- Calls that could only raise an error run again: `dot_outer(...,'all')` for point groups
  neither proper nor Laue, `perturbe`, `spinTensor` of a misorientation, `bingham_test`
  with `'chat'`, `transform2PolarRefernceFrame`, `char` of an `SO3FunComposition` and
  reading its `antipodal` after setting it, `crystalShape.tourmaline`, `expquat` of skew
  symmetric matrices, `noverk` with one scalar argument

### Interfaces

- `copper29.h5oina` (Zenodo 16902083) loads with orientations 90 degree off the map about
  the surface normal. The importer does what the header says; the header states a camera
  (`Detector Orientation Euler` 29.43, 73.71, 79.15) turned by 88.4 degree against the
  tilt axis, and AZtec computed the Euler angles with it. The {111} traces of 2227 twin
  pairs fit after a turn by 90.5 +- 0.4 degree. The `cameraAzimuth` formatter of
  `loadEBSD_h5` takes this angle from the header into `ebsd.opt.cameraAzimuth`, and
  `MTEX:turnedCamera` warns above 10 degree and names the turn; an explicit
  `'EulerCorrection'` skips it. All other Oxford files at hand, local and on Zenodo,
  stay below 5 degree. The turn is not applied by itself, since a specimen tilted about y
  under a wrong `Tilt Axis` gives the same header
- Z1 out of the surface for Oxford maps is verified: the traces of coherent twins in fcc
  metals, magnesium and calcite follow the twin plane for scan rotation pi and 0, and do
  not with Z1 into the surface (discussion #2636)
- An Oxford `.h5oina` phase without a valid space group took the space group of another
  phase or none. Each phase is read on its own, a valid space group first and the stored
  Laue class otherwise, with one case-insensitive lookup of the field names; both Ti
  acquisitions import as 6/mmm. `check_ebsdImportH5` covers the cases with one synthetic
  file of ten phases
- An HDF5 file with ten or more phases gave its pixels the wrong ones: HDF5 lists the phase
  groups by name, 1, 10, 2, ..., and `loadEBSD_h5` numbered them in that order. Entries read
  once per phase are sorted by the number of their group (mtex-toolbox/pymtex#11)
- EDAX writes the position -1111111 for a pixel it did not measure, and those rows ruined
  the unit cell estimate: `h5_edax.h5` loaded as a list of 4666 um spacing. `loadEBSD_h5`
  leaves them out (their number is `ebsd.opt.unplaced`), keeping the file ids so that
  `exportEBSD_h5` writes into the right rows; the map loads as an `EBSDhex`
- A `.ctf` with a tilted acquisition surface imported with its Euler angles in CS0 while
  the map lies in CS1. `private/ctfCorrection.m` undoes the tilt `AcqE2`, `AcqE3` before
  the 180 degree about y, `exportEBSD_ctf` applies it again. The AZtec map
  `MEA_ZrB2_60CR_1`, surface (0,-90,0), now agrees with its `.crc` export within 0.005
  degree (median 38 degree before) and with pymtex; without a tilt the import is bit
  identical. Of the bundled files `eclogite.ctf`, surface (0,90,0), changes
- `loadEBSD_ang` reads ASTAR files with setting 4 instead of 2, as pymtex does. The file
  does not state the setting, the import still says which one it assumed. Of the bundled
  files `ACOM.ang` changes
- An HDF5 map carries a frame with a fixed convention; a `plottingConvention` passed to
  `EBSD.load` goes into that frame
- Images in an HDF5 file keep their stored type; an 8 bit SEM image takes an eighth of the
  memory of a double
- EMSphInx may leave `MaterialName` empty, and the phases became A, B, C. An unnamed phase
  takes the name of the master pattern it was indexed with:
  `Fe(alpha-iron)[A2]{20kV}.sht` gives `Fe(alpha-iron)`
- `compile-mtex` ships `interfaces/hdf5_config`, without which the compiled MTEX imported
  no HDF5 map
- The DREAM.3D loaders named every phase `unknown` on the default cell, and a hexagonal or
  trigonal phase took the default `X||a*`. `interfaces/tools/dream3dCrystalSymmetry.m` now
  reads `MaterialName` and `LatticeConstants` beside `CrystalStructures` (SmallIN100:
  `Nickel`, a = 3.52; the Zircaloy slab of zenodo 3785085: `Zirc-alloy4` and `Zr`), puts
  the a axis of a hexagonal or trigonal cell along x, as DREAM.3D does, and gives phases
  of one name a letter each through `ensureCSArray`. The alignment is read off DREAM.3D's
  own IPF colours: on the Zircaloy slab the voxels it colours green, the corner its key
  labels <2-1-10>, lie 6.6 degrees from <2-1-10> with `X||a` and 28.4 with `X||a*`
- `grain3d.load` failed on the surface meshes of DREAM3D-NX 7.4 (simplnx 1.7) with
  "Expected DATASETNAME to be a non-missing string scalar": the triangle geometry names
  its arrays `Shared Vertex List` and `Shared Faces List` there, not `SharedVertexList`
  and `SharedTriList`. Both spellings are read; checked on the Small IN100 pipelines
  01-07 of that release, 788 grains (#2633)
- `data/EBSD/SmallIN100_MeshStats.dream3d` (176 MB) is no longer tracked, and with it Git
  LFS is gone from the repository: every clone with git-lfs installed downloaded the file
  against the 10 GB a month of LFS bandwidth of the organisation, which blocks all LFS
  downloads once it is used up. `mtexdatafile('SmallIN100')` gives the path and fetches
  the file on first use from release `v1` of `mtex-toolbox/mtex-data`, where the Python
  port reads it from. The six documentation pages, the two thumbnail scripts and the
  three `tests/slow` checks that read the file call it, so they also run from a release
  zip, which ships without `data/EBSD`
- Neper cuts its output path at the first dot, so with `neper.filePath` below a folder like
  `C:\Users\first.last` the grains went to another file and the import failed. Neper runs in
  `neper.filePath` with plain file names, and that path may hold dots and spaces
- `data/cif/olivin.cif` is replaced by `data/cif/olivine.cif`

### Plotting and Desktop

- `import_wizard` shows the map and Euler conventions as pictograms, chosen from the
  eight in a drop-down, and writes the chosen convention into the map's frame and the
  session; the import script is shown live next to the phase table, with copy, save and
  edit; a selection resting 0.5 s imports the file and a status band reports it; dark mode
  follows the MATLAB theme; pole figures name the Euler axes as the pictogram does, with
  a title, colorbars and Miller defaults per crystal system. Startup redraws less, pole
  figure densities take at most 100k orientations, and gridded IPF maps recolour in place
- `refFrameGeometry` draws the frame pictogram of every map and of the import wizard: the
  axis along the view is named at the crossing the arrows leave from, the other two are
  arrows with their names beyond the heads
- The labels of a key sector in `sphericalPlot` and of a `referenceFrame` take the
  theme's text colour; labels on a white box are black, so a dark theme keeps them
  readable
- R2026b's desktop no longer runs on Java, so `usejava('desktop')` reported none and
  `startup_mtex` skipped the MTEX menu. `desktop('-inuse')` detects both desktops and is
  false under `-batch`. `MTEXmenu` reads the branch name from `HEAD`, also in a worktree;
  `extern/getGitInfo.m` is gone
- `mapPlot` failed on zooming with widened y-limits: `resizeCanvas` tested x instead of y
- `mtexTitle` shows `||` as a parallel sign; LaTeX made a long dash of it
- `showOverbars` and `plot_spectra` ask `desktop('-inuse')`, since `usejava('desktop')`
  warns from R2027a on
- `plot(grains,'parent',ax)`, `plotHKL` and `plotUVW` on axes outside an MTEX figure
  failed after drawing with "Unrecognized field name "drawNow"": `newMtexFigure` returns
  a struct there, which has a `drawNow` without effect now
- A fibre or tangent vectors added to existing inverse pole figures, and tangent vectors
  added to a scatter plot, failed at an undefined variable

### Toolboxes

- MTEX runs without the Statistics and Machine Learning, Image Processing, Optimization
  and Curve Fitting toolboxes; without the first, `vector3d/find`, `EBSD/interp` and with
  them six core tests failed on `knnsearch`. Nearest neighbour and
  range searches go through `tools/math_tools/pointSearch.m`: with the Statistics toolbox
  it calls `knnsearch`/`rangesearch` at no cost (0.063 vs 0.065 s), without it the
  nearest neighbour in 2d and 3d comes from a Delaunay triangulation and the rest from a
  blockwise brute force search - 4.0 s instead of 1.4 s for 2e5 queries on 241000 map
  points, 5.4 s instead of 0.44 s for 1e4 on 1e5 directions. Callers: `vector3d/find`,
  `quaternion/find`, `orientation/find`, both `calcCluster`, `S2FunMLS`, `EBSD/interp`,
  both `hexify`
- Replaced outright, with identical results: `ordfilt2` by `movmax` in both
  `weightedBurgersVec`, `imdilate` by `movmax` in `SO3FunHarmonic/max('gradDescent')`
  (2.3 -> 0.03 s on an 80^3 grid), `pca` by `svd` with the sign rule of `pca` in
  `embedding/plot`, `mat2gray` and `fnval` by `rescale` and `interp1` in `export_crc`,
  and `pdist2`/`corr` in four tests. `S2FunBingham.fit` falls back to `fminsearch`
  without `fsolve`, the same `Z` to six digits
- Still toolbox only, and listed in the README: `calcCluster(...,'method','matlab')`,
  the `'lsqlin'` option of the RBF approximation and the optimal subsampling of MLS
  functions (`findOptimalSubset`). `orientation/calcInvTaylor` is removed, nothing used
  it; `vector3d/find` drops the undocumented `'distance'` option, which nothing passed

### License

- MTEX is licensed under the GNU General Public License, version 3 or any later version.
  `COPYING.txt` holds the text. Parts of MTEX are under version 3 already, `PatalaColorKey` and
  `extern/libDirectional`, and `finufft`, which the Python version needs, is under the Apache
  License 2.0, which goes together with version 3 of the GPL and not with version 2.

## MTEX 7.2 - 10/2026

Most of these are defects the Python port found in MATLAB, checked against the port or
an exact value through the MATLAB bridge (the audit is `docs/research/matlab-defects-audit.md` of the
port).

### Spherical and Orientation Functions

- `S2Fun.unimodal` indexed its coefficients by n^2+n+1 where the degree n was meant,
  giving mean 0.1629 and 9.72 at the centre for 1 and 97.85; and it rotated by
  `rotation.map(v,Z)` where `map(Z,v)` is meant, so a bump about (1,0,1) peaked at
  (-1,0,1). It is now `S2FunHarmonic(psi)` rotated onto v
- `S2DirichletKernel.halfwidth` returned pi for every N. The class uses the base
  `S2Kernel.halfwidth`, which now takes the first crossing of half the maximum (it
  minimised a squared difference over [0,3pi/4], which can stop on a side lobe):
  11.57 degree for N = 10, 21.38 for N = 5
- `mhyper` lost every digit for negative arguments, the alternating series cancelling:
  -797.5 for `mhyper([-50 -3 0])`, 0.0463. The argument is shifted to non-negative
  entries, which multiplies the mean by exp(c), and the series stops on a relative
  criterion
- `S2FunBingham` was normalised by libDirectional's saddle point approximation scaled
  by 4pi (mean 1.0377 for Z = [-10 -4 0]); it uses `1/mhyper(Z)` now. `fit` set `N` to
  the constant itself, solved the moment equations by the saddle point, and projected
  the directions on the rows of `a.xyz` as if they were columns, which skewed the
  confidence ellipse. The moments are `d log 1F1 / d Z_i` of `mhyper`, so the S2
  Bingham needs no MEX; the directions are normalised first
- `SO3FunHarmonic.interpolate` passed `varargin` to its LSQR operators as one nested
  cell, so no option reached them, and their NFFT cutoff defaulted to 1 where `eval`
  uses 4 (eval 1.8 % off, the adjoint 0.5 %). On a bandwidth 12 function the
  coefficient error falls from 2.1e-3 to 2.6e-4, at 1.4 times the time. Left: nodes
  within 0.02 rad are merged and their values averaged, which bounds the fit
- `SO3FunCBF/discreteSample` read the histogram index as cos theta in [0,1]
  (`acos(t./M)`) under an unnormalised CDF; samples lay about sqrt(2) too close to the
  fibre. The mean angle of 20000 samples is 10.60 degree against 10.58 expected.
  Indexing the row grid by a column of indices also gave a row, which broadcast against
  the column of azimuths
- `discreteSample(f,n,'range',[a b])` returned indices / 10000 in (0,1]; it returns the
  grid points. The `'weights'` default referred to an undefined `q`
- `kde1d(...,'bandwidth',b)` set the diffusion time t, while the bandwidth returned is
  sqrt(t)*R; `t = (b/R)^2` now, so a returned bandwidth passed back gives the same
  estimate
- `LSCV` read the squared norm through `eodf.components{1}`, which `conv`'s
  SO3FunHarmonic no longer has, so `calcKernel(...,'method','LSCV')` failed; with unit
  weights `1./(1-w)` was infinite. The weights are normalised as in `BCV`
- `calcKernel` gains `'UCV'` and `'conservative'`, ported from the
  Python port's `mtex/functions/halfwidth.py` (plan `docs/plans/halfwidth.md` there) as
  `tools/statistic_tools/selectHalfwidth.m`. Both minimise the exact MISE of the de la
  Vallee Poussin family over 60 geometric candidates, from the degree energies of the
  sample (UCV: the U-statistic of one transform at bandwidth 64, doubled once at the
  edge; conservative: energies cross-fitted over 8 folds at bandwidth 32, lowered by two
  jackknife errors), bounded below by a Bennett noise floor. `'groups'` folds by grain,
  `vector3d/calcKernel` and `EBSD/calcKernel` (folded by `grainId`) are new. For
  orientations `'KLCV'` stays the default, two to four times faster than UCV (1.5 s
  against 6.0 s at n = 10000), and `'groups'` selects UCV. The energies
  match direct pair sums to 1e-9 for 432, -43m with 222, triclinic and antipodal 432/432,
  and `calcDensity`'s symmetrisation on S2 to 1e-11; on the same samples the halfwidths
  equal the port's, the conservative one within its spread over fold seeds at n = 100.
  The SO(3) transform runs at oversampling 1.25 and cutoff 6 (1e-8, three times faster);
  a grain-folded copper map still takes 28 s against 5 s in the port, whose transform
  folds the lattice by the symmetry

### Geometry and Pole Figures

- `vector3d/refine` appended the south pole before the cap filter, which then compared
  against theta = pi and removed nothing; the pole and the skirt centroids were
  returned. The triangles on the pole are dropped and the filter reads the input's
  lowest point. The PoleFigureRefinement loop ends at 327 directions, not 367
- `PoleFigure` set `antipodal` on `allR{1}` only, after `repmat` had copied the grid,
  so a reader passing one grid per pole figure (Geesthacht) got different quadrature
  weights per pole figure: 2.15 instead of 2.27 mrd after `correct` and `normalize`
- `spatialTransformProjective.fit` ran the DLT on raw coordinates; with every tenth
  point moved by (30,-40) the twins map sampled row by row was 7193 off. Hartley's
  normalisation recovers it to 1e-14
- `vector3d/rotate` assigns `q.SS.frame` to `ori * v` since the frame membership of
  ADR 0003, which an `SO3TangentVector` refuses, its frame following from its
  reference; `ori .* tangentVector` errored. The result is converted to `vector3d`, as
  a `Miller` is

- `dislocationSystem(sS)` took one third of a hexagonal slip direction as the Burgers
  vector, but `Miller(1,1,-2,0,cs,'uvtw')` has length a already: titanium came out
  with 0.983 A for <a> and 1.844 A for <c+a>, where 2.95 A and 5.532 A are meant. The
  slip direction is taken as it is, so the dislocation tensor is three times as
  large and a density fitted with it a third

- the default line energy of a `dislocationSystem` is |b|^2 for an edge and 0.7 |b|^2
  for a screw dislocation, the isotropic line energy with Poisson ratio 0.3 and the
  common factors set to one. It was 2 and 1 for systems built from slip systems and 1
  for `dislocationSystem(b,l)`, which ignored the Burgers vector, so <c+a> cost the
  same as <a> in a hexagonal metal (discussion #2602, PR #2623). `calcGND` with
  default energies returns other values: the edge to screw ratio went from 2 to 1.43,
  and the scalar carries |b|^2. An explicit `u` is used as before

### Interfaces

- an `h5oina` that keeps its diffraction patterns (`Data/Processed Patterns`, LZF
  compressed, filter 32000) imported without a single property: the additions reader
  called `h5read` on every data set of the group and one `try/catch` dropped them all.
  `collectDataSets` now leaves a data set with more values than the map has pixels
  unread
- Oxford maps were aligned with their Euler angles by 180 degree about z, which puts
  Z1 into the specimen. With the map drawn x east, y south, the AZtec guide has X1 west,
  Y1 south and Z1 out of the surface for the usual scan, i.e. 180 degree about y. The
  `scanRotation` formatter of `loadEBSD_h5` now returns `Rx(180) * Rz(angle)`, and
  `loadEBSD_ctf`, `loadEBSD_crc` and `exportEBSD_ctf` assume the angle pi. Every Oxford
  import turns by 180 degree about x: IPF maps are unchanged, pole figures mirror at x.
  In the 13 local `h5oina` files that store them, the gradients of `Pattern Center X`
  and `Detector Distance` point along -X1 and +Y1 of the new frame, for angle pi and 0
  alike (discussion #2636). Z1 out of the surface is not verified on a known crystal
- `loadHelper` guessed the unit of Euler columns (radians unless an angle exceeded 15)
  and ignored `'radians'`; they are degrees unless `'radians'` is given, as the vector
  columns were. `'passive'` was inverted by the loader and again by
  `loadOrientation_generic`. Quaternion columns went to `quaternion` as one N x 4
  matrix and failed
- `exportEBSD_ang` and `exportEBSD_ctf` wrote the rotations relative to the map's
  crystal frame, while `loadEBSD_ang` builds EDAX's alignment (X||a* for hexagonal) and
  `loadEBSD_ctf` the default (X||a): mtexdata twins exported to .ang came back 30 degree
  off. `interfaces/private/rotationsInFileFrame.m` re-expresses them in the reader's
  frame; twins and forsterite round trip within 0.0006 degree
- `loadEBSD_ctf`'s space group fallback passed the string `',abc(:)'` as the lattice
- `loadTensor_generic` reads the number on the line after `density` (kg/m^3 to g/cm^3)
  unless a density is given
- `loadEBSD_ang` reads NanoMegas ASTAR files, recognised by the header line
  `# File created from ACOM RES results`, in nm, and takes the first quoted name of
  their `MaterialName 5000216 'Copper' 'Copper'` as the mineral; `'scanUnit'` sets the
  unit of any .ang file. `gridify` dropped `scanUnit`, so a unit other than um did not
  survive the import
- `hdf5_config/ThermoFisher.json` applies a half turn about y (Bunge 90/180/270) as
  `map_correction`: the xTalView manual (coordinate systems, p. 9) draws the pixel x
  axis opposite to the sample x axis of the Euler angles. It applied none, so maps were
  mirrored against their orientations. An HDF5 export writes the file's Euler angles
  back unchanged
- `loadEBSD_osc` drops the trailing placeholders of a scan stopped early (Euler 4pi at
  (0,0)), which collided on the first pixel and kept the map a list
- `loadPoleFigure_inel` reads INEL Fdt files (`data/PoleFigure/a52214s.int`, 13680
  directions on a ring from 27 to 36 degree): polar angle |khi|, azimuth phi, the
  reflection a Miller passed in or guessed from the file name with a warning
- `mtexdata` stores the MTEX version and the default plotting convention with a cache
  and rebuilds it when either differs; a cached Dubna ODF kept `y↓→x` in a `y↑→x`
  session

### EBSD Maps and Grains

- `EBSD/interp` searched the nearest cell among all cells, so a gridded map's NaN-phase
  padding was taken as a measurement; on copper at half the cell spacing 68 sites
  differed from the list
- `parentGrainReconstructor`: `mergeSimilar`, `mergeInclusions` and `mergeByGraph`
  clear `votes` and `graph`; `calcParentFromVote` indexed the merged grains by the old
  rows (an index error on the martensite map)
- `grainBoundary/simplify` and `refine` set `ebsdId` to 0 where a segment no longer
  runs between one pixel pair (a merged run; a resampled segment spanning several
  originals); it kept a stale pair. `calcGBND` with an EBSD map uses the segments with
  a pair. After a default `smoothBoundary` of twins, 110 of 2751 segments keep one
- `squarify` scattered with `phaseId(ind) = ...`, so of two measurements in one cell the
  later one was kept, a not indexed one over an indexed one; it writes the not indexed
  ones first. A forced `gridify` of eclogite.ctf lost measurement 415 to 592

### 3D EBSD and Grains

- `grain3d/principalComponents` of triangulated grains converted a matrix by `.xyz`
- `neper.simulateChildGrains` searched a parent's lamellae in a window of 50 grains and
  stopped when a parent had more (about 66 at the default width), leaving the others
  without children; it scans grain by grain
- `EBSD3square/curvature`: the dyads of `gradientX/Y/Z` with the unit steps; `curvature`
  and `calcGND` of a volume had failed in `latticeBasis` on the 8-corner cell
- `EBSD3`: `KAM` (neighbours along the three axes, `private/voxelAdjacency.m`), `fill`
  (nearest in x, y and z), `reduce` (every fak-th voxel per axis; it had returned the
  volume unchanged) and `fillByGrainId` (the lattice of `gridify`; it indexed by an
  undefined `ci`) work on the voxel lattice
- `grain3d/orientFaces` applied the new grain pair of a face by `flip`, which only
  swaps; a face given with one side kept ids, phases and misorientation that disagreed
  with `I_GF`. The pair is also read as grain ids, not positions in `I_GF`
- `grain3Boundary/calcGBND` at a misorientation weighted a face by `psi.eval(cos(omega))`;
  an `SO3Kernel` takes `cos(omega/2)`, as the planar `calcGBND` passes it. The Sigma 3
  GBCD of SmallIN100 peaks at 16.3 instead of 19.1
- `loadGrains_Dream3d` and `loadEBSD_dream3d` read fixed paths, `FaceData`,
  `CellFeatureData` and `CellData` under `/DataStructure/DataContainer`, and so failed
  on the output of the current DREAM3D-NX pipelines, which write `Face Data`, `Cell
  Feature Data` and `Cell Data` (#2633), and on every DREAM.3D 6 file. Both locate their
  data by data set name through `interfaces/tools/dream3dDatasets.m` and read the grid
  from the `_SIMPL_GEOMETRY` data sets of DREAM.3D 6 as well as from the attributes of
  DREAM3D-NX. Voxel orientations come from `Quats` where there are no `EulerAngles`.
  Checked on eight files of the simplnx `Data_Archive` release; the two files that
  loaded before give identical grains and voxels
- `grain3d.load` on a DREAM.3D file without a surface mesh raised "The file does not
  contain any grain information". It returns `calcGrains(ebsd,'grainId')` of the voxel
  data
- `EBSD3(pos,rot,phaseId,CSList,prop)` failed with "Too many input arguments": the
  `EBSD` constructor passes the grid options to `updateUnitCell`, and the override in
  `@EBSD3` took the unit cell only. The override is gone (#2638)

### Documentation

- S2FunOperations: the extrema of `15*sF1 + sF2` follow the normalised peak (97.847,
  -7.465); the gradient at X, which depends on the expansion (0.0012 here, 1.8e-4 on
  frameSymmetry), is described as a residue
- OrientationEmbeddings draws at least 1000 samples per halfwidth; the 13 smallest of
  40 asked for none
- OrientationImport, TensorImport and the two grain smoothing pages describe the fixed
  behaviour

- `data/Neper/my100grains.tess`, which NeperInterface, Grains3DOperations and
  Grains3DProperties load, was committed only on mtex-5.11 and ignored on develop as a
  Neper output; it is tracked now, and the stray `data/Neeper` folder of 2023 is gone

### Known, Not Yet Fixed

- `data/PoleFigure/Rigaku.DAT` is claimed by no reader
- `@EBSD/fillByGrainId.m:37` indexes by an undefined `ci`
- the .ctf export of the hexagonal copper map loses 67 pixels

## MTEX 7.1 - 09/2026

### Reference Frames

- a `@crystalSymmetry` accepted any reference frame, including a `@specimenFrame` -
  and since the crystal axes are read straight off `frame.basis`, that replaced the
  lattice by the identity without a word. Such an assignment raises
  `MTEX:wrongFrameClass` now. To give a crystal symmetry a plotting convention of
  its own, fork its frame: `fr = crystalFrame(cs.axes,'name',cs.mineral)`, set
  `fr.how2plot` and assign that
- `plotS2Grid` takes a `@referenceFrame` and returns directions of that frame, e.g.
  `plotS2Grid('upper',cs.frame)` for a grid of crystal directions. Which hemisphere
  is the upper one is then decided by the crystal frame instead of the session
  convention, and the result needs no `Miller(v,cs)` cast to be used as a crystal
  direction
- `SchmidFactor` no longer warns about a tension direction that states no reference
  frame, such as `vector3d.Z` or a plain plotting grid - only a direction or stress
  tensor that names a frame contradicting the one of the slip systems does

### EBSD Export

- `exportEBSD_h5` copies the file the data was imported from and writes only the
  changed data into the copy, so the result is still a file of the vendor's own
  format. `EBSD.load` remembers the file and the data sets it read in `ebsd.opt.h5`;
  another reference file may be named by `'reference'`. Changes to the phase list -
  a renamed mineral, a corrected lattice parameter - are written back into the phase
  header as well. Verified against Bruker, EDAX (.oh5 and .edaxh5), EMSphInx, Oxford
  and ThermoFisher files
- MTEX's own flat HDF5 layout, and the `'standalone'` flag that wrote it, are gone.
  Nothing could read it back: `loadEBSD_h5` picks its parser by matching a
  `/Manufacturer` attribute against `interfaces/hdf5_config/*.json` and the exporter
  wrote no such attribute, so `EBSD.load` on a file MTEX had just written died with
  "No Manufacturer config found for: unknown". A `.mat` file is the way to carry a
  map between MTEX sessions
- the text exporters are interfaces like the loaders they mirror, `exportEBSD_ang`
  and `exportEBSD_ctf`, with `export_ang` and `export_ctf` kept as wrappers. The
  symmetry codes of a TSL and of a Channel file are one table, `laueGroups`, read
  by the loaders and looked up by the exporters, and `TSL2pointGroup` answers both
  ways
- neither the ang nor the ctf exporter undid the Euler angle correction its loader
  applies, so importing an exported map turned it by 180 degree. An import/export
  cycle now reproduces the angles of the original file
- the .ang phase block stated symmetry codes 132 to 137 for the monoclinic and
  orthorhombic alignment variants. EDAX numbers only 32 point groups, so those codes
  were read back as space group ids and a monoclinic phase came back as tetragonal,
  failing the import with "a and b must be equal". The Laue code and the point group
  id are written now
- exporting a hexagonal map to .ang dropped the last column of every scan row,
  whether or not it held measurements, and stated NCOLS_ODD/NCOLS_EVEN accordingly.
  The cells that carry no measurement are told apart from the ones that do now, and
  a full hexagonal map exports and imports unchanged
- the ctf exporter renumbered phases by a loop that tested phase 1 rather than the
  phase it was about to renumber, and derived the grid from `unique` of the
  coordinates. Phases are written as Channel numbers them, 1 to N in the order of
  the phase table with 0 for not indexed
- the ang and ctf exporters state the column layout they write (`VERSION` for .ang),
  so the importer no longer has to guess it

### Plotting

- `plotSection(mdf,'axisAngle','Sections',6)` is between one and a half and two
  times faster, the wider margin on an otherwise idle machine. The time went to
  three places, none of them the data: the bounding circles of a region were drawn
  with 8641 points each, purely so that clipping them would not visibly cut a corner
  - they are sampled at a degree now, all circles of a region at once, and the end
  of every arc is bisected onto the boundary, which is both cheaper and more
  accurate. `orientationRegion` rebuilt the sector of rotational axes for every
  candidate vertex, although it is needed only for the ones at 180 degree. And
  `fundamentalRegion` now remembers the regions it computed - keyed on the
  rotations, the lattice, the convention and the mineral of both symmetries, never
  on the point group id, so two differently aligned symmetries of the same class
  cannot be confused
- an axis angle section coloured area outside the sector it draws, and left area
  inside it white. The reason is that a spherical region is bounded by small
  circles, so the polar angles belonging to a fixed azimuth angle need not form a
  single interval - close to the maximum misorientation angle the axis sector is cut
  open at its corners and eventually falls apart into separate caps, for the point
  groups `m-3`, `23` and `mmm`. `plotS2Grid` kept the bounding box of such a region
  and punched NaN holes into it, which a surface survives but `contourf` does not -
  it draws straight across the gap. The grid is now assembled from strips that have
  one interval per grid line, and each strip is contoured on its own; where an
  interval splits in two or two merge into one, the strips share that grid line, so
  the cells between them are drawn as well. This is [issue
  #209](https://github.com/mtex-toolbox/mtex/issues/209). The new method
  `thetaIntervals` returns the components, where `thetaRange` returns only their
  hull. It solves for the crossings with the bounding circles in closed form, where
  `thetaRange` used to walk a discretisation of ten thousand
  polar angles per grid line - a spherical plotting grid is built about four times
  faster now, and its boundary is exact rather than snapped to that discretisation.
  As a further side effect the grid of a disconnected region is no longer padded out
  to the bounding box, so a narrow sector costs a fraction of the points it used to
- a three dimensional spherical plot, `plot(sF,'3d')` and friends, ignored the
  plotting convention it was given whenever that convention happened to equal the
  session default - the whole of the pristine x-east / y-down / z-into-screen
  alignment - and used its own tilted camera instead. It told a convention the
  caller had passed from the one its callers append for their own data by comparing
  values; the two are marked apart now, so a convention handed in is always honoured
- a small circle drawn on a plot that covers both hemispheres went into whichever of
  the two axes happened to be current - the lower one, even for a cone around an
  axis in the upper hemisphere - and the part of it that crossed the equator was
  clipped away at the rim instead of being continued in the other half. An upper and
  a lower hemisphere are two axes but one plot, and they know about each other now,
  so `circle`, markers, labels and everything else added with `hold on` reaches both
  of them, each showing the part that falls into its hemisphere. Drawing the two
  halves by hand, one `'upper'` and one `'lower'` plot per hemisphere, is no longer
  necessary. This is [issue #330](https://github.com/mtex-toolbox/mtex/issues/330).
  Passing `'upper'` and `'lower'` together gave a single hemisphere as well, fewer
  axes than passing neither - it now means the same as asking for both
- a three dimensional spherical plot lost its X / Y / Z arrows when the annotation
  moved into the `sphericalPlot` constructor - `plot(...,'3d')` never builds one.
  The decision lives in `annotateFrame` now, shared by `sphericalPlot` and both 3d
  builders. `plot3d` also draws a spherical grid on the `'grid'` flag, off by
  default
- `restrict2Upper` and `restrict2Lower` added their condition even when the region
  already carried it, and `sphericalRegion/plot` draws one boundary per condition,
  so the same circle was drawn twice. The polar grid was drawn after the boundary
  and painted out its middle, leaving the two antialiased flanks - the boundary read
  as two hairlines instead of one thick circle
- a contour plot with `'log'` died on a non positive minimum:
  `logspace(log10(colorRange(1)),...)` returns complex levels as soon as the lower
  bound is not positive, and a contoured ODF routinely has a small negative minimum.
  The levels start at the smallest positive value in the data now, and fall back to
  linear spacing when nothing is positive. This closes [issue
  #1691](https://github.com/mtex-toolbox/mtex/issues/1691)
- `plotSection(odf,'contourf')` errored in `intervalsFromBreaks`, where `repelem`
  returns a row for a single grid line and the two halves of the stack did not
  concatenate
- the arrows of a Schmid factor plot were drawn at the length of a `@Miller`, which
  is a reciprocal lattice spacing rather than a length in the plot. Both are
  normalized now
- a compact grain boundary plot showed spiky joins under R2024b and later. The patch
  path uses round joins now
- `annotateFrame` took the axes names from the session default unless the data lived
  in a crystal frame, so a pole figure of a rolled sheet was labelled X / Y / Z while
  its data was expressed in RD / TD / ND. It reads the frame off whatever names it -
  a frame handed in directly, the frame of a symmetry in the argument list, or the
  `'dataFrame'` option a spherical plot carries over from the data - and annotates
  from it whenever that frame names its axes differently from the session frame. A
  frame that agrees with the session goes on through the `pfAnnotations` preference,
  which is what keeps that preference able to replace the labels or switch them off
- `'complete'` answered with a `@sphericalRegion` built from the option list alone, so
  an `'upper'` in that same list was resolved against the session default rather than
  against the frame the data lives in. With a rolling frame - z out of the screen -
  against the default z into the screen that is the hemisphere the projection does not
  show, and `plotPDF(...,'contourf','complete','upper')` drew a contour whose XData
  was NaN outside the equator: empty axes under a colorbar still showing the range of
  the data
- `axisAngleSections` did not transpose its symmetrised orientations, where every
  other section class does. `ODFSections/plot` and `quiver` recover the data index of
  a plotted point with `1+mod(ind-1,length(ori))`, which needs the orientation index
  to run fastest, so plotting data with `'complete'` coloured the markers by the wrong
  orientation
- `arrow3d` called a bare `surf` per iteration, which replaces the axes content unless
  it is held, so a list of arrows left only the last one -
  `arrow3d([X,Y,Z],'label',{'x','y','z'})` drew one arrow and three labels, two of
  them next to nothing. An antipodal vector is doubled internally and lost half of
  itself the same way
- `EBSD/plot` passed neither `'parent'` nor `'doNotDraw'` to `crystalShape/plot`,
  which sets up a standalone 3d view - `view(3)`, `vis3d`, axes off, the rotate widget
  - when it creates the figure. Nothing of that belongs on a map, which has a plotting
  convention of its own; it was avoided only by the map figure happening to exist
  already. The axes is named now, as `grain2d/plot` and the pole figure route always
  did, and the branch assigns the output handle the other branches assign
- `plotPDF`, `plotIPDF`, the two `ODFSections` methods and `orientationPlot` draw a
  random subset once the orientation list passes their threshold, and say so. Passing
  `'points'` is that same subsampling asked for deliberately, so the notice and its
  two lines of advice appear only when the decision was the function's own

### Figure Layout

- the `@mtexFigure` layout is a pure function of a spec struct in `@mtexLayout`:
  `measure` reads the geometry off the figure and is the only step that touches a
  graphics property, `solveLayout` is arithmetic from a struct to every position, and
  `apply` writes back. `resolve` drives the three until the reserved decoration band
  stops moving. `@mtexFigure` keeps its name, its appdata key and every property
  external code reads - `ncols`, `nrows`, `axisWidth`, `axisHeight`, `tightInset` and
  `figTightInset` are written back onto it
- a settled layout writes nothing at all - `apply` skips any position within half a
  pixel of where it already is - so the scale bar listener and the resize callback
  stop being fed work that changes nothing. Relaying an unchanged figure went from
  14-107 ms to 0.3-3.1 ms. The unconditional second pass is gone: the band really does
  depend on the axes size, so it is a fixed point, but every fixture converges after
  one pass
- a command that builds a figure a plot at a time laid it out after every plot
  command, each layout invalidated by the next command. `plotPDF` of three pole
  figures called `drawNow` thirteen times and measured the axes seventeen times.
  `mtexLayout.hold` suspends the layout and returns an `onCleanup` that resumes it,
  wrapped as `layoutHold` for the eleven commands that build a figure this way.
  3.88 s to 2.11 s for three pole figures, with the layout unchanged. The 26
  `'doNotDraw'` flags those commands passed per call are gone; holding the figure
  covers them. `plotSeismicVelocities` is not held - it ends in no `drawNow` to
  release into
- `dataTextInset` read the extent of every text object by switching its units to
  pixels and back, and each switch forces a graphics update: on an axes holding a
  contour about 20 ms per object, and `measure` runs it five times per plot. On an
  axes seen straight down z the data to pixel map is the axis aligned scale, so the
  extent is read in data units and mapped - checked at 0.000 px against the pixel read
  over 76 text objects in ten plot types. Measured over a thirteen case suite: -24%
  overall, -43% on a contoured three pole figure plot, -49% on six. A `'3d'` plot
  turns the camera and keeps the round trip
- the colorbar hung off the axes box itself, so a `northoutside` bar landed on top of
  the title and `plotPDF` lost its (100), (110), (111) labels. It clears the
  decorations on its side now, measured separately from the band reserved for the bar
  itself. On a 3d axes it hangs on the plot box rather than on the rectangle the axes
  was given - a 3d axes inscribes its box in that rectangle so that no rotation can
  take it out of it, and a bar hung on the rectangle stood off the plot by that margin
  and was drawn to the height of the rectangle: 780 px beside a plot of 484
- MATLAB has two `Location` values per side, `'south'` inside the axes and
  `'southoutside'` beside it, and only the second was read, so
  `mtexColorbar('location','south')` put the bar on the east, standing up. The
  trailing `outside` is stripped and the rest is the side, `'manual'` excepted.
  `AxisLocation` follows, since `@mtexFigure` places every bar it owns beside the axes
  and an inside location still drew the numbers inward, on top of the spheres
- MATLAB reports `TightInset` `[0 0 0 0]` for an axes whose camera has been placed, so
  the layout reserved nothing for the rulers of a 3d orientation plot and handed it the
  whole figure - in a Bunge box the phi2 label sat 29 px left of the figure and Phi 17
  px below it. Such an axes is measured a second time with every camera mode on auto,
  the values put back before the modes. Only an axes that draws rulers takes that
  measurement; a spherical plot or a crystal shape draws none and is laid out as before
- a figure is capped at the screen it is centred on. Six phi2 sections of aspect 4:1
  ask for a figure 1290 px wide, which centred on a 1024 px screen starts at -133 with
  both outer columns off the edges - and on 1440, 1920 and 2560 the same figure asks
  for at least the full width. With the bound reaching the solver through the
  measurement, a pinned axis height became a maximum and the grid is chosen the way it
  is for free axes, on which arrangement keeps them largest, so four sections of ratio
  1:4 stack instead of standing in one long row
- three ways a published page came back cropped, all of them a figure that ends up
  smaller than what it draws: `xlabel` writes into a text object the axes has carried
  since it was created, so the measurement token never noticed it; the figure was
  resized to the plan once, and resizing invalidates the measurement, so the layout
  that followed asked for a wider band with nothing left to grow the figure to; and a
  resize cannot grow the figure at all, so a pinned axis height took the room the
  screen would allow and drew over the edge
- a published figure gets no MTEX menu - adding one makes MATLAB show a menu bar the
  figure did not ask for, and the snapshot then measures the window against a canvas a
  menu bar shorter. The paper follows the canvas and the resize is flushed, so a print
  reproduces the figure rather than the geometry of the one before it, and a resize
  that leaves the figure the size it was last measured at is ignored - that is a print
  rearranging the window mid capture, not a user resizing it
- the decoration band is measured on one reference axes, and `plot(...,
  'takeThisAsReference')` says which one where the first guesses low - a longer
  colorbar label, an axis label the first axes does not carry. Measuring every axes
  was fixing a problem `@mtexFigure` does not have: it lays out axes of equal size for
  MTEX's own plot commands, and three pole figures, the case that occurs, differ by
  half a pixel
- `adjustFigurePosition` called `calcBestFit`, which exists nowhere in the repository,
  and had no callers itself; `private/cBarSize` duplicated the colorbar band with a
  different fallback constant and had none either; `getPixelPos` documented
  `TightInset` as normalized, which it is not. All three are gone, with `cbx`, `cby`
  and a nested test script. Two fixes alongside: the `DefaultAxesCreateFcn` guard
  indexed `dbstack` at 2 without checking the stack was that deep, and the MTEX menu's
  visibility toggles called `drawNow` inside the per axes loop, so one click on Grid
  or Labels cost a full relayout per axes
- `tests/core/check_mtexLayout` asserts about numbers rather than graphics objects and
  runs in 70 ms; `tests/plotting/check_publishedFigure` states the invariants a page
  rests on. `tests/plotting/figureZoo` draws one plot of every kind the published pages
  contain and `publishFigureZoo` publishes it under the preferences the website build
  sets, so a change to the sizing is looked at across all of them at once

### Figure Size

- the size of a published figure was decided by three things that have nothing to do
  with the plot: the fraction of the screen `figSize` asks for, how many axes share
  the figure, and the tight inset, which was added on top of the axes rather than
  taken out of them. On top of that `clf('reset')` keeps a figure's Position, so a
  plot inherited the size of the one before it. `setMTEXpref('sphericalAxisHeight',h)`
  pins the height of a single spherical axes to `h` pixels; the width follows the axes
  aspect ratio and the figure grows to fit
- `setMTEXpref('axisBox',[w h])` states the rectangle every other kind of axes has to
  fit into and `setMTEXpref('axisArea',a)` the area it may cover, whichever binds
  first: a wide map is stopped by the width, a tall one by the height, and a square one
  by the area, so it does not carry more of the page than a wide one of the same
  height. Empty, the default for all three, is the layout as it was
- a `'figSize'` keyword scales the size the preferences state rather than replacing it,
  so `'large'` is a fixed multiple of the page instead of 0.8 of whichever monitor
  built the figure. The five keywords were spelt out at three call sites and are one
  `figSizeFactor`. `ipfColorKey` stops forcing `'small'` and follows the rule
- `'keepAxisSize'` is expressed as a pinned axis height rather than as a branch of its
  own - it asks for exactly what a pinned height asks for, that the figure grow around
  the axes instead of the axes shrinking to fit
- `outerPlotSpacing` is a stored scalar rather than the minimum of the field the
  colorbar and legend bands grow, where an asymmetric margin could not survive a pass
- an `@orientationPlot` lays out after its plot box is filled, since the aspect ratio
  it is sized from is read off the camera

### Orientation Gradients, Curvature and GND

- `log(ori,ori_ref)` in the left tangent space did not reduce the pair by crystal
  symmetry, while `angle(ori,ori_ref)` always did. A left tangent vector is `ori *
  inv(ori_ref)`, and the symmetry acts between the two factors - the equally valid
  representatives are `ori * s * inv(ori_ref)` - so once the product is formed it
  can no longer be reduced, and the pair has to be reduced first. It was not, so two
  neighbouring pixels stored as different symmetric representatives of their
  orientations - which is a property of the file, not of the material - came back as
  a rotation of up to 180 degree instead of the fraction of a degree that really
  separates them. Every `EBSD.gradient`, `gradientX/Y/Z`, `curvature`, `calcGND` and
  `WBV` number inherited that. This is [issue
  #194](https://github.com/mtex-toolbox/mtex/issues/194), open since 2016;
  `@ThomasChauve`'s reading of Pantleon 2005 was right all along.

**Numbers move.** The affected pixels are not rare: of the neighbour pairs in the
shipped datasets 1.7 percent (forsterite), 5.8 percent (csl), 7.0 percent (twins)
and 62 percent (titanium) were computed from an overstated misorientation. Denoising
a map with `smooth` rewrites the orientations of a grain consistently and hides the
effect, which is why the GND and WBV example sheets - both of which denoise before
they compute - are unchanged, to 3e-6 percent and bit for bit respectively. Without
denoising they are not: the weighted Burgers vector of the undenoised `single`
dataset had a mean norm of 15.7 against the 0.127 it has now, on all three stencils.

### Points On A Grain Boundary

- `insidepoly`, the fast point in polygon engine MTEX uses in place of MATLAB's
  `inpolygon`, reported points sitting exactly on a grain boundary as off it - but
  only ever on one side of a map, the side with the largest x. The engine brackets
  each edge by a half open interval in x, which is what makes the crossing count
  right where two edges meet, and it used that same bracket for the on-boundary
  test. A vertex that is a local maximum in x is the excluded end of both edges
  meeting there, so no edge ever looked at a point sitting exactly on it. The
  bracket is closed for the on test now and stays half open for the crossing count.
  On the map of [issue #2527](https://github.com/mtex-toolbox/mtex/issues/2527) this
  made 504 of the queried boundary points come back wrong, and
  `grains.isOuterBoundary` found 110 boundary grains instead of 147

- `isOuterBoundary` no longer asks that question at all. The envelope it lays around
  the map is spanned by vertices of the grains themselves, so which grain it touches
  is a matter of vertex identity and is read off the polygons directly - exact,
  faster, and independent of how a point lying on a boundary is classified

### Plasticity

- there is no `slipSystem.hcp` and there will not be one: which slip and twinning
  systems carry the deformation of a hexagonal material, and at which critical
  resolved shear stress, is a property of the material and the experiment rather
  than of the lattice. The placeholder that used to warn and then return nothing -
  which made `dislocationSystem.hcp` fail with "Output argument sS not assigned" -
  now raises an error that lists every predefined hexagonal family,
  `slipSystem.basal`, `slipSystem.prismaticA`, `slipSystem.pyramidalCA` and the
  rest, with the Miller indices of each, so the set can be put together on the spot
- `slipSystem/SchmidFactor` checked the reference frames in one direction only: it
  caught a specimen stress tensor against crystal slip systems, but not a crystal
  tensor against slip systems already rotated into specimen coordinates by `ori *
  sS` - that combination silently returned a Schmid factor computed across two
  frames. The tension direction syntax `sS.SchmidFactor(r)` checked nothing at all,
  so the very same computation warned or stayed silent depending on whether it was
  written as a direction or as a uniaxial stress tensor. Both branches now apply the
  same test, and the warning carries the identifier `MTEX:frameMismatch` so it can
  be switched off. A crystal direction has to be stated as a `@Miller`, since a
  plain `@vector3d` is taken to be a specimen direction
- `calcTaylor(eps,sS,'plasticWork')` returns the sum of the slip amounts weighted by
  their critical resolved shear stresses. The Taylor factor `calcTaylor` returns
  otherwise is the total slip activity, which equals the work only when every CRSS is
  one - so a set of slip systems with differing CRSS was being ranked by the wrong
  quantity
- `calcLankford` selects the contraction path by minimising that work rather than the
  slip activity, prints `Rbar` and `deltaR` under their own names, compares angles
  with `isnull` instead of exact equality, and validates RD, ND, theta, rho and the
  weights. Covered by `tests/core/check_calcLankford.m`

### VPSC Files

- a VPSC texture file is now recognised by its fourth header line - the Euler angle
  convention and the number of orientations - instead of by the string `TEXTURE AT
  STRAIN` on the first. Only VPSC **output** carries that marker, so the weight
  (`.wts`) files that are handed to VPSC, and the files `export_VPSC` itself writes,
  were both rejected as "Interface VPSC does not fit file format!". Reading back
  what MTEX exported now works
- the convention letter is honoured rather than assumed: a file announcing Kocks
  (`K`) or Roe (`R`) angles is read in that convention instead of being silently
  treated as Bunge. `export_VPSC` likewise writes the letter that matches the angles
  it wrote, and defaults to Bunge rather than to the `EulerAngleConvention`
  preference, which may be one VPSC cannot express

### Fundamental Regions

- `orientationRegion/checkInside` tested whether its two symmetries are trivial by
  comparing them against a freshly constructed `crystalSymmetry`, i.e. it built a
  symmetry object on every call only to throw it away. `orientationRegion/cleanUp`
  calls it a few hundred times, so this was the bulk of `fundamentalRegion(cs,cs)` -
  and an axis angle section plot builds the fundamental region twice. The comparison
  object is built once now; `fundamentalRegion` is about three times faster and
  returns bit identical regions

### Axis Distributions

- `calcAxisDistribution` takes `'minAngle'` and `'maxAngle'`, so the axis
  distribution can be restricted to the rotations an axis angle section shows rather
  than always covering the whole fundamental region. It works the same way on an
  ODF, on an MDF, on a `@symmetry` and on an `@orientationRegion`, and passes
  through `plotAxisDistribution` and `calcAxisVolume`

```matlab
adf = calcAxisDistribution(mdf,'minAngle',20*degree,'maxAngle',40*degree)
```

### Import Wizard

- the phase table is where a phase is edited. `Symmetry` and `Align` are categorical
  columns and therefore drawn as dropdowns, the lattice parameters are numeric
  cells, and every edit is funnelled through one rebuild that reads the whole row,
  because a lattice ties its parameters together. `Align` offers the twelve axis
  alignments - X parallel to u, Z parallel to w - that construct on every lattice,
  measured rather than guessed, and a frame that none of them reproduces still
  imports, reads as `(custom)` and survives an edit to an unrelated cell
- the `Phase` column was a `uint8`, so a negative phase number saturated to zero. An
  `.ang` numbers its indexed phases from 0 and its not indexed one `-1`, so
  `ferrite.ang` showed phase 0 on both rows
- the window came up at a fixed 1300 × 700 - wider than a 1024 × 768 screen -
  because `WindowState` `'maximized'` does not resize a uifigure at all, it keeps
  the `Position` it was given and reports itself as maximized. The figure is
  constructed at the size of the primary monitor now, before it has a single child,
  so the layout tree is built once at its final size, and the plotting path is
  warmed up while you are still browsing for a file
- a `uiaxes` is created at 400 × 300 and a `uigridlayout` corrects that only on its
  next layout pass, after the callback that created it has returned. So every map
  was rendered twice, and the scale bar - which sizes itself from the footprint of
  its label in data units - kept the sizes of the small axes, 27.3 px against 77.4
  px for the reference frame triad. The plot tabs parent their axes directly now
- the import is exported as a script by `buildImportWizardScript`, which fills the
  template in `templates/import/` from the wizard's own state - the phase list as
  edited, the plotting convention, the Euler correction, the selected data set and a
  closing plot of the dominant phase
- what is between a double click and the map on screen is only the IPF Z plot now.
  The tabs of the imported data set are appended after the first paint, and only
  dropping the previous data set's tabs runs before it - deleting a tab after an
  MTEX plot has been drawn can invalidate the uifigure canvas and leave intact
  graphics objects visually blank. So the images tab, which has to stay the last
  one and could only be kept there by deleting and recreating it, is appended by
  the first import rather than existing empty from the start
- the generated import script reads like something a person would write. A lattice
  parameter read from an HDF5 file is a float32 widened to double and was spelled
  `4.03999996185303`, which pushed the mineral name off the screen - it is written
  to the shortest decimal that still reproduces the stored value, `4.04`, and the
  mineral name and its color start a line of their own. A color that the palette
  `str2rgb` reads has a name for is written as that name, `'LightSkyBlue'` rather
  than `[0.529411764705882 0.807843137254902 0.980392156862745]`
- generating the script echoed the editor's `Document` object, some forty lines of
  the script again as one escaped string, into the command window - and then opened
  the script behind the maximized wizard window. The new document is made active
- importing wrote to the command window - the HDF5 configuration block, and for an
  EDAX file the note about the assumed Euler setting. The wizard states what it
  found in its own info table and offers the Euler alignment as a dropdown, so both
  were talking past it. It imports with `'silent'` now
- the coordinate systems panel lost its title bar, which is what set the height of
  the whole top row - the two labels inside it already say what it is
- the two coordinate system pictograms were 16 committed PNGs of a bent elbow with
  X, Y and Z painted into the pixels: a different drawing from the reference frame
  indicator in the corner of the map, with no symbol at all for the axis leaving
  the screen, and labels that could never be anything but X/Y/Z. They are drawn now
  by `refFrameGeometry`, which is what `@scaleBar` draws the map indicator with -
  moved out of that file into `plotting/plotting_tools/` so both share it. The
  images are gone
- and the Euler pictogram is labelled by what the file calls the frame its Euler
  angles refer to. An Oxford `.h5oina` states them as the orientation of the
  crystal CS2 to the sample surface CS1 and carries `Sample Surface Direction
  Labels` for it, X1/Y1/Z1 by default. Not `Sample Primary Direction Labels`:
  CS0 is a sample frame the user may define on top - the rolling system of a
  sheet, the foliation system of a layered rock - and the file relates it to CS1
  by `Specimen Orientation Euler`, which is zero in all nine Oxford files of the
  corpus because nobody defined one. EDAX carries no labels in its files but
  names the Euler axes A1, A2, A3 in its coordinate settings dialog. No vendor
  gives the *map* a reference system of its own, so that pictogram shows the axes
  names of the frame the data lives in - the very ones the map indicator draws
- the two dropdowns above the pictograms are written in the same axes names, so an
  Oxford map offers `Y1↓→X1` and the Euler frame of an EDAX import `A2←A1↑`,
  instead of a generic `y↓→x` standing next to a picture labelled otherwise. That
  is `referenceFrame/conventionChar`, which is how a convention is written in
  frame labels everywhere else in MTEX
- the generated import script stated its plotting convention only through
  `plottingConvention.default`, which never reaches data that lands in a named
  frame - anything from an Oxford instrument does, in `specimenFrame.measurement`,
  and a named frame carries a convention of its own. So the script ended with a
  line that did nothing and the map came out the vendor way regardless. The
  convention goes into `EBSD.load` now, the hook every loader implements, with the
  session default set alongside it for everything derived later. This also drops a
  comment claiming the convention had to be applied after loading "so that file
  metadata cannot override it" - measured both ways, the order makes no difference
- the three IPF axes were built together the first time any of them was shown, at
  0.19 s each. They are built one at a time now, like the map tabs already were,
  which leaves the warm-up run before the first import with one axes to build
  instead of three

### EBSD Import

- an Oxford import attached `specimenFrame.measurement` to the map, so every `.ctf`,
  `.cpr` and Oxford HDF5 map came back claiming the axes X1, Y1, Z1. CS1 is the
  sample surface, the frame Oxford states its *Euler angles* in - the map has no
  vendor reference system at all, and MTEX rotates the Euler angles into the map
  frame on import anyway. The three loaders attach no frame now, like every other
  vendor, so the data follows the session frame and displays X, Y, Z. A convention
  passed to `EBSD.load` is applied the way `loadEBSD_ang` already did it, by setting
  the session default - which also fixes it reaching Oxford data at all, since the
  named frame it used to land in carried a convention of its own and ignored the
  session. `specimenFrame.measurement` remains as the frame to move data into when
  CS1 is what you mean
- `loadEBSD_h5` dropped its options on the branch that applies the default EDAX
  Euler setting, so the note about that assumed setting could not be suppressed by
  `'wizard'` and printed even for the import wizard. The branch cannot carry a
  `'setting'` - the one above it caught that case - so forwarding the options only
  ever reaches the suppression flags
- a Bruker file was read at two units at once: `Bruker.json` took the position from
  the beam column and row index, step 1, and the unit cell from `XSTEP`/`YSTEP` in
  micrometre. `gridify` then sized its lattice from the micrometre cell - 17.8
  million nodes for 2.66 million measurements, 85 percent of them empty - or refused
  a grid altogether. The micrometre columns `X SAMPLE`/`Y SAMPLE` are read now:
  `h5_bruker.h5` imports in 1.6 s instead of 65.7 s, and `BCWQ10min2.h5` gridifies
  at all
- a `.cpr` file that declares more phases than it describes - Channel 5 writes one
  short when it stitches projects - died with "Unrecognized field name phase13". The
  undescribed phase keeps its slot, so every phase after it stays where it is, and a
  warning says so
- an Oxford `.h5oina` stores its EDS element maps beside the EBSD data rather than
  inside it, so they stopped being imported when `loadEBSD_h5oina` was retired. A
  config's `additions.group` may be a list now, subgroups are descended into and
  prefixed, and the EDS header arrives as `ebsd.opt.eds.header`. A coarser EDS
  raster is not a property of this map and is skipped with a warning
- `calcUnitCell` honours `'GridResolution'`, `'GridType'` and `'GridRotation'`. All
  three were reachable from user code and dead on every route out of the function -
  a scalar resolution errored, a pair was ignored three times over. This is [issue
  #2600](https://github.com/mtex-toolbox/mtex/issues/2600)
- a property need not be one number per pixel - a forescatter image has five diode
  channels, an RGB one three. `gridify` kept only the first of them, silently;
  `squarify` and `hexify` share one `scatterProp` now that builds `r × c × k`
- a `@notIndexed` phase carrying a name and a colour - a thresholded mask promoted
  to a phase of its own - reported `NaN` as its colour and was drawn as nothing and
  left out of the legend. `phaseList/get.color` asks the phase now
- `trim` cuts a gridded map to the smallest rectangle containing data, dropping the
  empty rim that registering, rotating or masking leaves. Unlike `subGrid` it only
  removes rows and columns that are entirely empty, so notIndexed pixels enclosed by
  measurements survive
- `calcMesh` interpolated the deformation field over the whole lattice and then
  overwrote every measured node with its measurement, and built three
  `scatteredInterpolant` over the identical point set. One interpolant, three value
  sets, evaluated only where nothing is measured; a complete grid skips the
  interpolation entirely

### Pole Figure Import

- `loadPoleFigure_siemens` split the counts at blanks, but a D5000 file writes them
  in eight character fields and a five digit count fills its field, so two
  neighbours like `9512.0011184.40` were read as one number and the ring lost a
  value. The fields are cut by width now: on `data/PoleFigure/siemens.dat` the mean
  intensity of the 111 pole figure goes from 406.9 to 1975.2 and its maximum from
  19092.6 to 22885.6, while the first count, which had no neighbour to merge with,
  stays the same
- `loadPoleFigure_nja` read the data block from a fixed line number with a zero
  based offset, which skipped the first measurement of every file, and the
  reflection from fixed header token positions. The block is located after the
  `&NoValues=` line and the reflection read from `&H=`, `&K=`, `&L=`; the count is
  checked against what the header announces. `seifert-111.nja` keeps all 2121
  values
- both are pinned by `tests/core/check_poleFigureImport`, the first test of the
  pole figure readers

### 3D EBSD and Grains

- `calcGrains` on an `EBSD3square`: 6-connected voxel pairs, the boundary criteria of
  the planar case, `minPixel` by culling and one re-segmentation, and a closed
  triangle surface with analytically signed `I_GF`, two triangles per voxel face.
  Triangles rather than quads because vertex-moving smoothing keeps them planar.
  The face between voxels `a < b` sits on the far side of `a`, so its corner
  lattice index comes from `a`'s subscript; taking `max(a,b)` shifts every inner
  face by one voxel and leaves the total volume exactly right. No morphological
  closing yet, so grains do not grow across unindexed voxels and `'alpha'` is not
  accepted. SmallIN100, 100^3 voxels: 6 s, 812 grains against the file's 794
  feature ids at an adjusted Rand index of 0.9994, 757562 triangles against its
  757564; xnovo t1, 1.2M voxels, 2.6 s, ARI 0.9988 against the vendor grain id
- the criterion selection and the segmentation core are `grainBoundaryCriterion.
  byOptions` and `segment`, since `@EBSD/private` is unreachable from a subclass
  method folder; `doSegmentation` is gone and the 2D callers build the pair list
  themselves
- `calcGrains(ebsd,'grainId')`, 2D and 3D, connects pixels with the same stored id -
  `gbcCustom` takes a property name and reads it at evaluation time - and treats an
  id of 0 as no grain. Ids are renumbered by connectivity: 794 DREAM.3D ids give
  813 grains
- `loadEBSD_dream3d` is rewritten for the `DataStructure/DataContainer` layout and
  returns an `EBSD3square`; it and `loadEBSD_xnovo` store the vendor label as
  `grainId`. `grain3d`'s `phaseMap` argument is live, xnovo's map being `0:n-1`
- `EBSD3/plot` fills in the orientation and property branch: the values reshape to
  the voxel grid and reach `volshow` as a scalar or an rgb volume, sampled nearest
  neighbour so a boundary stays where the measurement puts it. Unindexed voxels
  take the white background, since slice planes carry no per voxel transparency
  and `volshow` rejects NaN
- `EBSD3/slice` returned the plane through the origin whatever plane it was given,
  because `plane3d/project` dropped the plane's offset. And a section keeps its
  measurements where the specimen has them, so one not in the xy plane was seen
  edge on; `slice` now hands the section a frame whose plotting convention looks
  along the plane normal, and no data is rotated to suit the picture
- `uniqueCS` indexed the CS list with braces although it is an object array, so
  `EBSD3.load` raised on every file it detected
- `vector3d/round2zero` reduced `all(all(..))` over two dimensions only, so `rotate`
  failed on any 3D array
- `grain3d/smoothBoundary`, `reduceBoundary` and `refineBoundary`, designed against
  the literature survey in `docs/adr/0009`. The boundary network is a stratified
  complex, so smoothing goes stratum by stratum (Maddali, Ta'asan, Suter 2016):
  quadruple points and the hull fixed, triple lines smoothed as curves between
  their quadruple points, then the faces between the triple lines. The filter is
  any `boundaryFilter` of the 2D pipeline, unchanged; `'scheme','coupled'` is the
  DREAM.3D behaviour, and a `prepare` hook leaves room for face-normal filters.
  `reduceBoundary` is label-aware vertex clustering on a coarser lattice
  (Rossignac and Borrel 1993; `'quadric'` for Lindstrom's placement): the key
  carries the grains at a vertex and its hull planes, so triple lines, quadruple
  points and the hull survive by construction. Two triangles folded onto one
  vertex triple with opposite winding cancel as a chain, so faces are kept by the
  net orientation sign per key, never by dropping duplicates. `refineBoundary` is
  1-to-4 midpoint subdivision
- `grain3Boundary` gains `edges` and `nodeType` in DREAM.3D numbering, +10 on the
  hull, 11 for a hull vertex inside one grain; `I_VF` is sized by `allV`. On
  SmallIN100, 757k triangles: edges 0.18 s, node types 0.16 s, reduce by 2 to
  293k faces 0.57 s (quadric 0.91 s), ten Laplace or Taubin iterations 1 s. The
  largest grain keeps its volume to 0.02% under the quadric placement and 0.3%
  under Taubin; the median per-grain change is 11% for Laplace and 4.6% for
  Taubin; the total is exact, the hull being fixed
- tests: `core/check_calcGrains3d`, `core/check_boundary3d`,
  `slow/check_calcGrains3dData` on the LFS dream3d file, a `grainId` round trip in
  `check_calcGrainsCases`. `slow/check_gbnd3d` fails before and after on
  `gbnd.CS`, which an `S2FunHarmonic` no longer has
- the chapter: Volume Data and Slices, Grain Reconstruction, Smoothing and
  Boundary Network are new pages, and the opener orders them

### Grain Reconstruction

- `calcGrains` could return an indexed grain below `'minPixel'`. The culling happens
  before the decomposition, and it changes the map the alpha closing runs on - a
  pixel reaching its grain over a Voronoi face bridge can lose that bridge when
  other pixels are culled elsewhere and then be found isolated. The postcondition is
  enforced after the segmentation now, at no measurable cost
- variant type grain reconstruction is available from `calcGrains` itself

### Phase Transitions

- `calcParent2Child` returned a different relationship for the same misorientations
  in a different order. Every place that reduced the data drew a random subsample -
  two calls disagreed by up to 0.4 degree - and the trimming resolved ties by input
  order. The subsample is a stride through an angle sorted list now, so it is a
  function of the misorientations alone: repeat calls and permuted input agree
  exactly
- the iteration is a trimmed fixed point iteration on a named objective, and it
  searches the misorientation fundamental zone by default rather than trusting
  `p2c0`. On martensite that answers 1.46 degree away from where the iteration
  started at Kurdjumov-Sachs lands, and fits better - KS is simply not in the best
  basin. **This changes results** for every caller that does not pass `'local'`, by
  about 1.4 degree in `p2c` and several degrees in a habit plane computed from it.
  `'local'` remains the right choice for refining a relationship already trusted and
  for many small fits in a loop, where the fixed cost of the scan dominates. The
  derivation, the measurements and the rejected alternatives are in Fitting an
  Orientation Relationship and in `docs/adr/0005-parent-to-child-fit.md`
- `calcParentEBSD` reported variant 1 and packet 1 for every pixel without an
  orientation, `min(...,[],2)` returning `NaN` as the value but 1 as the index. Both
  ids are `NaN` there now

### Sampling and Approximation

- `optimalSample` and its spherical sibling move their points by L-BFGS instead of
  by gradient descent. The functional is badly conditioned, which is exactly what
  gradient descent is slow on: at the point it reaches after 325 iterations on
  `SO3Fun.dubna` the Hessian still has 12 negative eigenvalues, i.e. the iteration
  is crawling along a saddle. Roughly an order of magnitude in time to equal
  discrepancy on SO(3), a factor 3 on the sphere. The left tangent space trivializes
  the tangent bundle of SO(3), so the secant pairs may be accumulated as they are;
  on the sphere they are parallel transported along the geodesic of every step
- the descent method is selectable, `'method','lbfgs'` (the default) or
  `'method','steepestDescent'`, following the convention of `calcKernel` and
  `calcCluster`. `'memory'` goes back to meaning the depth of the L-BFGS memory,
  and steepest descent is that iteration with an empty memory
- the weights are a softmax block of the same quasi Newton iteration rather than an
  alternating inner solve, which drops the simplex constraint, `mlsq` and
  `innerIter` and lets the memory see the coupling between where a point sits and
  how much mass it carries
- asking for weights together with a `'warmUp'` could return the equal weights `1/M`
  without a single weight step ever having run: the weights are held fixed during
  the warm up, so the termination test degenerated to its orientation half. The warm
  up ends at that point now and the weight step takes over
- the MLS classes use the Wendland weight by default. A `'plateau'` weight is
  available, constant on the inner 60 percent of the support and tapering with a C1
  smoothstep, which spreads the local fit over the whole neighbourhood - a
  concentrated weight makes the fit hinge on the few nearest nodes and swing
  whenever their ranking changes under the moving evaluation point
- the automatic regularization onset of the MLS classes was an absolute threshold.
  The amplification of a perfectly distributed neighbourhood is not one but a floor
  that grows with the degree and the dimension of the manifold - 2.63 to 4.31 on S2,
  3.63 to 40.8 on SO(3) for degree 2 to 6 - so a flawless equispaced SO(3) grid
  regularized 95 percent of its pages at degree 6 with nothing to correct. The onset
  is placed relative to that floor now, measured once per ansatz space and cached
- `equispacedSO3Grid` took its resolution from `maxBeta` and `maxGamma` alone, so a
  specimen symmetry, which narrows alpha, delivered fewer orientations than were asked
  for - a quarter of them for 222 or mmm, an eighth for a 432/432 misorientation grid.
  Every triclinic call is bit identical; over eleven symmetry pairs the delivered count
  is 0.94 to 1.20 of what was asked, the spread the triclinic cases always had. A
  caller passing a non-triclinic specimen symmetry now gets four times the points and
  four times the work - the auxiliary grid of `SO3FunMLS` goes from 2472 to 9709 nodes

### Orientation and Spherical Functions

- `WignerD(ori,'kernel',psi)` dropped the kernel: the option was parsed by nobody,
  the expansion ran to `maxSO3Bandwidth` and the result disagreed with
  `calcFourier(SO3FunRBF(ori,psi,1))` by the kernel's Chebyshev coefficients and by
  its length
- `SO3FunCBF/grad` symmetrised over the crystal symmetry only, while `eval` averages
  over the proper specimen group as well, so the analytic gradient described a
  different function as soon as the specimen symmetry was not trivial
- `SO3FunRBF.approximate(ori,values)` accepts nodes and values, as `interpolate`
  does - it assumed an `@SO3Fun` or a function handle and died in `orientation/cat`
- `harmonicMethod` opened by assigning to a local `eps`, which shadows the builtin
  for the rest of the function, including the two places that sparsify the system
  matrix at machine precision. The threshold therefore scaled with the amplitude of
  the function it must not depend on
- `sphericalHarmonicTrafo` is fixed for high bandwidth
- `eval` hands the mex only the coefficients it reads and probes the symmetries only
  when they can be used, so evaluating a bandwidth 128 function at bandwidth 32 no
  longer copies 44 MB for nothing - 68.5 ms to 12.9 ms, output bit identical. The
  NFFT oversampling is halved and `multiplicityZ` is cached on the symmetry
- `calcComponents` with `'seed'` and `'radius'` together died with "Index exceeds
  the number of array elements": `accumarray` sizes its output by the largest
  subscript it is handed, so every mode no seed came close enough to was missing
  from the end of the weights
- a fibre ODF is the mean over the crystal orbit of `h` and the specimen orbit of `r`,
  so its Radon transform is too, but `SO3FunCBF/radon` normalised by the crystal orbit
  alone. With a nontrivial specimen symmetry the pole densities came out too large by
  a factor - measured against the harmonic transform of the same ODF, 321 with 222 was
  7 times the correct value and is now equal to it to machine precision. A trivial
  specimen symmetry is one orbit either way and is unaffected. Which of the two
  directions is the single one is chosen by name rather than by swapping the pair,
  which left the caller's shapes behind
- `SO3FunRBF/calcFourier` repeated the whole weight vector where `symmetrise` returns
  `(CS x SS) x nCenter`, running the symmetries fastest - so every center but the
  first got another center's weight. Visible with non uniform weights and few centers,
  where the symmetrised path is taken
- the `delta` of a `Gaussian` is the width of `exp(-(x-m)^2/delta^2)`, not the standard
  deviation, which is `delta/sqrt(2)`

### Color Keys

- `ipfHSVKey` came out all red for any real triclinic cell - the hue spanned 0.0017
  of the color wheel instead of all of it. The `rho = 0` reference is `outOfScreen -
  center`, which is the zero vector exactly when the fundamental sector is a
  hemisphere, since then its barycenter is its pole. `crystalSymmetry('-1')` escaped
  it only by accident, its center being `zvector`. There is a fallback to the
  frame's east now, and `-1` still warns that a hemisphere with antipodal boundary
  identification has no topologically correct key - that part is real
- that warning was raised in two wordings by three keys and could not be switched
  off, neither call passing an identifier. It is one message with the identifier
  `MTEX:noTopologicalColorKey` now, and goes through `mtexWarning`, which drops the
  backtrace and wraps the text
- a plain `directionColorKey(cs,'antipodal')` failed with "Unable to use a value of
  type Miller as an index": `dir2color` is filled only from an explicit option but
  was called unconditionally. It falls back to the HSV key now, which is what a bare
  `directionColorKey` shows when it is plotted. This closes [issue
  #2515](https://github.com/mtex-toolbox/mtex/issues/2515)
- `ebsd('notIndexed').color = 'blue'` was refused with "There are no indexed data in
  this variable!": the setter went through `pL.CS`, whose getter strips every not
  indexed phase and then errors. A not indexed phase is a phase like any other and is
  drawn on every phase map; the getter right beside it already carried the case, only
  the assignment was missed. Same for `grains('notIndexed')`. This closes [issue
  #2604](https://github.com/mtex-toolbox/mtex/issues/2604)

### Rotation Angles and Embeddings

- the angle of a rotation was `2*acos(|a|)` of the real quaternion component, which
  loses a small angle through cancellation next to `a == 1` and floors at about
  `sqrt(eps)`, i.e. 2e-6 degree - a `rotation.byAxisAngle(v,1e-9)` had angle zero.
  A single rotation takes its angle from the vector component norm with `atan2`
  now, in `quaternion/angle`, `log`, `logRight`, `homochoric` and `power`; two
  quaternions take the signed chord `4*asin(|q1 -+ q2|/2)`; and the symmetric
  `angle(ori)` of one argument uses the same form for every orientation close
  enough to the identity that the symmetric equivalents cannot compete, which is
  exactly where `acos` was inaccurate. `log` of an exact half turn is pi times the
  axis, where `sign(0)` made it the zero vector. Still on `acos` of the maximal dot:
  `angle(o1,o2)` under symmetry, `angle_outer` and the `'max'` branch, since
  `orientation/dot` would have to hand back the winning equivalent
- `embedding/double` and `setDouble` packed the tensor components by hand, with an
  index list, scale factors and a Cholesky factor per Laue class, about 540 lines
  that had to be extended for every new class. `embedding.id` now closes the span
  of the identity embedding under the three spin matrices by Gram-Schmidt and
  keeps that orthonormal basis on the object; `double` projects onto it and
  `setDouble` is its exact inverse, and nothing branches on a Laue id. The
  dimension agrees with the old packing for every Laue class except `mmm`, whose
  three rank two tensors sum to an isotropic one, so 15 coordinates become 10.
  Invariance under the proper group, the inverse and the isometry hold at 1e-15 on
  all eleven classes. Ported from the Julia implementation
- `embedding/project` printed one line per descent iteration

### Tensors

- `tensor/rotate_outer` contracted one index per pass through `EinsteinSum`, each
  pass a permute of the whole array. The leading half of the indices is now
  contracted from the left by a Kronecker power of the rotation matrices and the
  trailing half from the right, two `pagemtimes` and no permute, which is what
  `embedding(ori)` spends its time in. At a million rotations rank 4 goes from
  1.59 s to 0.94 s and rank 6 (at 1e5) from 2.55 s to 0.66 s; rank 3 pays for a
  Kronecker square it does not fill and goes from 0.40 s to 0.52 s
- a right sided tangent space is expressed in crystal coordinates and a left sided
  one in specimen coordinates, but a `@spinTensor` came out of the conversion with
  the constructor default `specimenSymmetry('1')` either way - correct by accident
  on the left, crystal coordinates declared as specimen coordinates on the right. A
  spin tensor keeps the frame it was computed in now

### Display, Conventions and Warnings

- the plotting convention arrows were written out literally in three places and
  ignored the `UTF8Output` preference, which `@Miller/char` and
  `@crystalSymmetry/char` honour - with it switched off every convention header
  printed mojibake. `plottingConvention.arrows` is the single source now and
  `str2rot` parses the ASCII forms back, so printed output round trips in both modes
- `UTF8Output` says what the command window can render, so a caller that writes
  anywhere else names the set it wants instead of following it:
  `plottingConvention.arrows('UTF8')` and `char(pC,'UTF8')`. Without that the import
  script the wizard generates - read in the editor, not the console - stated its
  convention as `'y^->x'` on a machine with the preference switched off
- a display states its plotting convention in the header line and, when the
  pictogram describes the convention completely, nowhere else - the
  `outOfScreen`/`north`/`east` listing below only repeated it. A `@crystalSymmetry`
  states it in crystal directions
- the deprecated `plottingConvention` alias on `@vector3d` and `@EBSD` is gone. Its
  setter forked the session frame onto one object by ordinary get-modify-set, which
  is the fork family that a read only `how2plot` ended. Use the frame idiom instead,
  as Axes Alignment shows
- `mtexWarning` wrapped its lines to exactly the window width in a narrow command
  window, so the command window wrapped them a second time, usually inside the
  indent. One column of slack removes it

### Maps, Images and Transforms

```matlab
mg = mapImage(ebsd.bc,ebsd)              % an EBSD map joins as one of the images
mg = mapImage(bse,'dxy',0.05,'name','bse')
[u,peak,pos] = xcfShift(imA,imB);        % u is the displacement FROM A TO B
T = spatialTransformShift.fit(pos, pos + u, 'weights', peak);
T = spatialTransformDrift.fit(posA,posB,'slowScan',xvector);
ebsd = transform(ebsd,T)                 % and transform(ebsd,inv(T)) back again
v = interp(mg, eval(inv(T),target.pos))  % resample through a transform
ebsd = gridify(ebsd,gridLayout(-xvector,yvector))
ebsd = gridify(ebsd,gridLayout(otherMap))
gL = ebsd.layout                         % read the layout back off a map
```

- a `@spatialTransform` fixes its direction once: `T` maps a position in one frame
  to the same physical point in the next, and `T2 * T1` applies `T1` first. Filling
  an output grid therefore always uses `inv(T)` - for each target pixel, ask where
  it came from. `T * pos` evaluates, as for a `@rotation`. `EBSD/transform` takes
  one instead of the bare function handle it used to
- declaring a multi stage model is `+`, composing fitted ones is `*`, and the two
  are different operations. `*` simplifies and decides by value: an operand
  reporting `isid` disappears, and an unfitted prototype has zero coefficients, so
  `spatialTransformShift * spatialTransformDrift` is a bare drift with the shift
  silently gone. `+` keeps both stages and drops only a literal
  `spatialTransformId`. Note `+` chains the maps rather than adding the
  displacements, unlike the `+` of a `@vector3d`
- two affines absorb into a third; anything else composes into a
  `spatialTransformComposite` that keeps its stages. Every subclass is named for the
  distortion it models - shift, affine, polynomial, homography, a linear spline down
  the slow scan direction, a scattered field - and fits itself from two point sets
  through one weighted bisquare solver, so a low confidence measurement is outvoted
  rather than dragging the fit. `inv` is exact where the model allows it and
  otherwise iterates the displacement field back, saying so when the field folds;
  `discretize` collapses a chain of any length into one interpolated field
- differently modelled transforms share a base class, so a chain of hops is one
  array rather than a cell array
- `xcfShift` divides the region two images share into tiles and phase correlates
  each against its counterpart, returning a sub pixel displacement per tile and the
  height of the correlation peak that produced it. The peak height is the fit
  weight, not a diagnostic - a tile that landed on featureless background must not
  get an equal vote. `u` is the displacement FROM A TO B: the feature at `pos` in A
  is at `pos + u` in B. Given two `@mapImage` the answer is in specimen units
  instead of pixels. Only the region where both images are finite is tiled, so
  padding left by an earlier resampling is excluded rather than correlated against
- a `@mapImage` grid is regular - an origin and two perpendicular step vectors, with
  `pos` derived rather than stored. That is what separates it from an `@EBSDgrid`,
  which stores a position per pixel and so may be rotated, sheared or distorted; an
  image is none of those, since a distortion is applied by resampling onto a new
  regular grid. So `interp` is a `griddedInterpolant` and `pos2ind` is a projection
  and a round. `size`, `numel` and `length` describe the ARRAY of images, not the
  grid - the opposite choice from `@EBSD`; the grid is `gridSize(mg)`
- `mapImage/transformReferenceFrame` lays the array out in another `@gridLayout` - a
  transpose and two flips, nothing resampled - and turns the map that travels with
  it, so `ebsd.bc` keeps sitting beside the image pixel for pixel. `edgeMap` is the
  transform that makes a band contrast map comparable to a backscatter image:
  absolute brightness is not comparable, boundaries are. An image pre-processed for
  registration - gamma compressed, filtered - is simply another entry in the
  sequence, with the identity as the transform between it and the image it came
  from; there is no `registerOn` property saying which channel to register on
- `mapImage/plot` draws the image in micrometres where it sits, so it overlays the
  map without either being permuted
- a `@gridLayout` names the direction each array index advances along, dimension 1
  first, and any axis aligned one may be asked for - which is what puts a map in the
  same array order as an image it is to be compared with pixel by pixel. `gridify`
  takes one as well as `'columnMajor'` and `'rowMajor'`, which are now just the two
  layouts aligned with x and y, and `ebsd.layout` reads it back off a map. Nothing
  is resampled - `layoutIndex` works out the transpose and two flips relating two
  layouts and `EBSDsquare/transformReferenceFrame` applies them to a map that is
  already gridded. A layout no permutation can reach is refused; a rotated or
  sheared grid is put as close to the one asked for as a permutation can get,
  exactly as the flags always did
- `spatialTransformProjective.byTilt` states a tilt that is known rather than
  fitting one, which is two physical numbers and a centre where a general projective
  transform is eight coefficients
- `assignGridIndex` modelled the inner cell size as a function of the outer
  coordinate alone. That is exact for a trapezoidal drift but holds the size
  constant in precisely the direction a perspective varies it: on a tilted map the
  size runs 0.92 to 1.12 of nominal along the scan. The size is fitted affinely in
  both lattice coordinates now, and integrated across a big step rather than sampled
- a `@spatialTransform` sequence displays as a table, stage by stage. Why an array
  of them is a chain rather than a collection is
  `docs/adr/0007-transform-array-is-a-chain.md`
- a hop of the TrueEBSD workflow is measured, fitted and applied as its
  `@spatialTransform`, in specimen units. `job.shifts{n}(m)` is the measurement
  stage m was fitted to - tile centres, shifts and peak heights - and `undistort`
  composes the hops between a map and the reference and reads map and image once,
  at where the inverse sends each pixel of the common grid. A resampled map sits
  on its image grid. On the WC-Co example the affine hops are unchanged, the tilt
  hop moves by 0.01 px median, and the residuals agree to two decimals
- the base class of the transforms carries `char`, the product of two matrix
  transforms and the fit of a stage, so `spatialTransformTilt` is a composite with
  a default stage list and `spatialTransformRigid` an affine that only moves. The
  projective stage of a tilt is weighted by the correlation peaks like every other
  stage
- `imboxfilt` averages over the pixels that exist at the border and around a
  missing value, where the box used to repeat the border pixel

### Build and Housekeeping

- MTEX has no Image Processing Toolbox dependency anywhere. `imresize` and
  `normxcorr2` were left in one check of the TrueEBSD workflow, which is gone - the
  constructor compares the `@gridLayout` of every entry instead
- the pole figure and ODF wizards still run the retired GUIDE code, whose finish
  step reached the editor through the Java bridge
  `com.mathworks.mlservices.MLEditorServices` and therefore crashed from R2025a on.
  They use the documented editor API now, and the fallback that was meant to catch
  the failure - and itself raised "Not enough input arguments" - works. This closes
  [issue #2387](https://github.com/mtex-toolbox/mtex/issues/2387)
- the `insidepoly` mex binaries are rebuilt for all four platforms against a
  libstdc++ that MATLAB actually ships, `compile-mtex` builds its include list from
  the tree, and `makeRelease` drops `doc/html` from every release rather than only
  from the betas
- `SchmidtFactor.m` is spelt `SchmidFactor.m`
- a structural checker for the documentation runs in CI, so a `See also` entry or a
  link pointing at a page that does not exist is caught before it is published
- every page of `doc/` was run and read back, so the prose describes the figures, the
  numbers and the console output the code on the page actually produces. Twenty
  chapters and the diagrams they link to, together with the smaller corrections the
  pages exposed in `calcPoleFigure`, `fibre/fit`, `EBSD/interp`, `grain2d/hist`,
  `localOrientationGrid`, `SO3TangentVector/display`, `loadEBSD_h5` and
  `applyEulerCorrectionTable`. `CLAUDE.md` states the rule that an edit leaves no
  trace of itself, and `doc/CLAUDE.md` the markup traps a published page falls into
- `docs/adr/0008-frames-carry-symmetry.md` reverses the carrier choice of ADR 0003:
  the point group moves onto the reference frame and objects carry frames, so the
  symmetries that exist only to give a frame somewhere to live disappear. It is a
  design decision, not yet an implementation


## MTEX 7.0 - 08/2026

### Grain Reconstruction

`calcGrains` covers small grain removal, alpha shapes and gridded as well as
arbitrarily placed data in a single call. Its second output replaces the previous
`ebsd.grainId = ...` assignment and marks pixels belonging to no grain - not indexed
or removed by `'minPixel'` - by `grainId == 0`. All boundary criteria are objects of
type `@grainBoundaryCriterion` (`gbcAngle`, `gbcSoft`, `gbcFMC`, `gbcVariants`,
`gbcCustom`), so any per pixel property may be segmented and every phase may get a
threshold of its own

```matlab
grains = calcGrains(ebsd,'angle',{10*degree,15*degree}) % one per phase
grains = calcGrains(ebsd,gbcCustom(ebsd.bc,10))  % segment by band contrast
grains = calcGrains(ebsd,'soft')                 % a soft threshold
```

Fast multiscale clustering `@gbcFMC` - the criterion for deformed material where no
single threshold angle works - has been rewritten. It judges two clusters by their
misorientation against their own internal spread, fits a lattice curvature so that a
bent grain is not mistaken for a scattered one, and clusters each phase separately,
which lifts the adjusted Rand index on a benchmark of deformed maps from 0.84 to
0.96 at a third of the runtime. Note that `calcGrains(ebsd,'fmc',cmaha)` used to
fall back to angle thresholding without saying so

```matlab
grains = calcGrains(ebsd,'fmc',0.5,'minPixel',10,'verbose')
```

The new data set `mtexdata EMSphinx` illustrates this in Grain Reconstruction.
Advanced Grain Reconstruction shows how to write a criterion of your own, Markovian
Clustering the second way of turning one into grains. Two new commands complete the
picture

- `calcGBND` estimates the distribution of grain boundary normals, in specimen or in
  crystal coordinates, 2d and 3d
- `cleanUpPseudoSym` detects grains split by pseudo symmetric indexing - by the
  tortuosity of the separating boundary - and reassigns the affected pixels

```matlab
gbnd = calcGBND(grains.boundary('Fo','Fo'),ebsd('Fo'),'halfwidth',10*degree)
gbcd = calcGBND(gB,grains('Fo'),moriRef)   % for a fixed misorientation
gbnd = calcGBND(grains3.boundary)          % 3d, specimen coordinates
[ebsd,grains] = cleanUpPseudoSym(ebsd,grains,mori,'threshold',1.5)
```

### Grain Boundaries in Walk Order

The segments of a `@grainBoundary` are not an unordered list anymore. They are
sorted into chains - maximal runs of segments joined at vertices where exactly two
segments meet - so that consecutive segments share a vertex. Any other vertex is a
junction and terminates a chain. Each chain occupies a contiguous block of rows and
is oriented such that the grain in `gB.grainId(:,1)` lies to the left of the walk
direction

```matlab
gB = grains.boundary
gB.chainId, gB.chainSize, gB.isChainStart, gB.isChainEnd, gB.isClosed
gB.arcLength, gB.chainLength   % length along and of the chain
gB.chainV                      % vertex ids, chains separated by NaN
```

This is what allows to coarsen or to refine a boundary as a curve instead of as a
bag of segments. All of the following keep the junctions exactly where they are, so
which grains touch, and where, is unchanged

- `simplifyBoundary(grains,epsilon)` drops every vertex whose removal moves the
  boundary by less than `epsilon` - Douglas Peucker on each chain - which turns the
  pixel staircase into the straight line it approximates
- `reduceBoundary(grains,n)` is the blunt alternative, keeping every n-th vertex
  regardless of shape
- `refineBoundary(grains,delta)` resamples each chain at equal arc length instead of
  subdividing its segments, which only made the staircase finer
- `isOuterBoundary(grains)` tells which grains border the map, no longer obvious
  once an alpha shape has traced it

The walk order is also what gives `curvature` its sign: a segment is stored with the
grain in `gB.grainId(:,1)` to its left, so a positive curvature bulges into
`gB.grainId(:,2)` - for the whole map at once, not only for one grain at a time.
Which of the two grains ends up in the first column is not decided by
`grains(k).boundary`, so put the grain the sign is meant to refer to there

```matlab
gB = flip(gB, gB.grainId(:,2) == grains(k).id)   % grain k to the left
kappa = gB.curvature                             % positive = convex
```

Grain maps saved before the walk order are turned the right way round when they are
loaded - a grain whose segments enclose `-area` is reversed by `grain2d.loadobj`,
which leaves a well formed file untouched. See Boundary Curvature.

What used to be `smooth(grains)` is called `smoothBoundary(grains)` now - `smooth`
on an `@EBSD` denoises orientations, something entirely different - and it performs
all three steps by default: simplify at `d/sqrt(2)`, `d` the pixel spacing, which
removes the grid and nothing else, refine, and only then the Laplacian smoothing it
used to do on its own, which without the first two cuts the corners off a curve

```matlab
grains = smoothBoundary(grains,5)
grains = smoothBoundary(grains,5,'noSimplify','noRefine')   % as before
```

The old name still works and still does the old thing, so a script written against
it keeps its grain areas and its segment count. Since the first two steps change the
number of segments, switch them off wherever `gB.ebsdId` is read per segment.

Which algorithm smooths is a choice now, made by passing a `@boundaryFilter` - the
same pattern as the `@EBSDFilter` of `smooth(ebsd,F)`

```matlab
grains = smoothBoundary(grains,taubinFilter)
grains = smoothBoundary(grains,curvatureFilter('smoothingLength',3))
```

`laplaceFilter` is the default and unchanged, `taubinFilter` unshrinks after every
pass where a Laplacian shrinks without bound, `curvatureFilter` replaces the
iteration by a single sparse solve whose knob is a **length** rather than an
iteration count, and `huberFilter` keeps a genuinely faceted boundary faceted.
Advanced Grain Smoothing compares them.

### EBSD Import

All HDF5 flavours are handled by one json driven interface `loadEBSD_h5`, so no
format has to be guessed and a new vendor is a matter of a json description rather
than of a new interface. The import wizard is started by `import_wizard` and exports
the import as a script

```matlab
ebsd = EBSD.load('data.h5')                  % no format guessing needed
ebsd = EBSD.load('data.h5','dataSet',2)      % or 'dataSet','Area 2'
ebsd = EBSD.load('data.h5oina','dataSet','EBSD') % not the post processed data
ebsd = EBSD.load('data.h5','headerOnly')     % phases, header and data sets
ebsd = EBSD.load('data.ctf','EulerCorrection',rotation.byEuler(pi,0,0))
```

- a file holding several maps - EDAX areas, Oxford slices, EMSphInx scans - lists
  them on import and lets you pick one by `'dataSet'`, whose path is kept in
  `ebsd.opt.dataSet`. Previously only the first one was imported, without a word
- Oxford files may store the map as recorded and as cleaned up by the vendor
  software - both are offered as data sets of that file, the cleaned up one is
  imported by default and the recorded one by `'dataSet','EBSD'`
- reference frame corrections are unified across `ang`, `ctf`, `crc` and `h5` files
  and stored in `ebsd.EulerCorrection`
- Oxford `h5oina` files state the misalignment between the map and the Euler angle
  reference frame - AZtec shows the map in beam view but the orientations in camera
  view - as `Scanning Rotation Angle`. MTEX now reads it instead of assuming it, as
  it still has to for `ctf` and `crc`. Orientations imported from `h5oina` change by
  that angle, usually 180 degree, and now agree with the same map imported from a
  `ctf`
- EMSphInx writes the EDAX `ang` and HDF5 layouts, but counts the phases from 0 and
  flags a pattern it could not index by 255, where EDAX counts from 1 and keeps 0
  for not indexed - so every phase used to come out shifted by one. Its `ang`
  carries no vendor marker at all and is recognized by its empty phase descriptions;
  `'EDAX'` and `'EMSphInx'` overrule that guess. Pixels an ROI mask kept out of the
  run - a valid looking phase at orientation (0,0,0) with every quality measure zero
  - are marked notIndexed instead of fusing into one huge spurious grain
- the file header is kept in `ebsd.opt.header` and readable by `'headerOnly'`
  without importing the data at all, the SEM / PRIAS images an EDAX map comes with
  in `ebsd.opt.electron_image`, as the Oxford electron images already were
- faster import, automatic column and degree/radiant detection

The formats `ang`, `osc`, `oh5` and `edaxh5` may all hold the very same map, but
were interpreted differently. They now agree on the alignment between Euler angle
and map reference frame, on the crystal axes alignment used by EDAX - x parallel to
a for triclinic, trigonal and hexagonal lattices, now available for any symmetry by
the option `'EDAX'` - and on the point group of the phases, where `ang` and `osc`
used to report the Laue group `622` instead of `6/mmm` and `432` instead of `m-3m`.
As the `setting` is not stored in the file, the most common setting 2 is assumed
instead of leaving the Euler angles uncorrected - state one of `'setting',1` to
`'setting',4` yourself, or switch the correction off by `'setting',0`

```matlab
ebsd = EBSD.load('data.edaxh5','setting',3)  % not the assumed setting 2
cs = crystalSymmetry('321',[4.9 4.9 5.4],'EDAX')   % x // a
```

Phases of Bruker files keep their International Tables number and atomic basis in
`cs.opt.spaceId` and `cs.opt.atoms`. Fixed along the way: `ang` files whose header
contains a stray carriage return - as written by some EDAX exports - silently lost
their first data point.

### EBSD Grids

Both representations - the gridded map and the plain list - are accepted everywhere,
and `EBSD(ebsd)` and `gridify` convert between them at any time. Data that would
lose measurements by being gridded - two of them falling into the same lattice cell,
or positions too irregular to span a raster - is never gridded and comes back as a
list with a warning saying why. A plain list can also be asked for explicitly

```matlab
ebsd = EBSD.load(fname,'noGrid')     % this import
setMTEXpref('gridifyOnImport',false) % every import
```

One syntax had to go for this: `ebsd(x,y)` used to be the measurement closest to the
coordinate `(x,y)` on a list, while on a gridded map the very same expression is the
pixel in row `x` and column `y`. Since almost every file now arrives gridded, that
silent difference would decide itself by the data rather than by the script, so
`ebsd(x,y)` is an error now. Ask for the coordinate by name

```matlab
ebsd('xy',x,y)   % the measurement closest to (x,y), grid or list
ebsd(i,j)        % the pixel in row i and column j, gridded map only
```

Both grid classes accept a **rotated** grid now. `@EBSDhex` in particular no longer
stores `dHex` and `isRowAlignment` - those could express only two orientations - but
derives them, together with `offset`, `dx` and `dy`, from the unit cell and the
pixel positions.

### EBSD Analysis No Longer Needs a Grid

Computations that used to require `gridify` now work on any `@EBSD` - a plain list,
a phase subset, or a gridded map alike. This concerns the orientation gradient and
everything built on it: `curvature`, `calcGND` and the gradient method of
`weightedBurgersVec`

```matlab
kappa = curvature(ebsd)      % no ebsd.gridify needed
gnd   = calcGND(ebsd,dS)
```

They are computed on the virtual lattice MTEX derives from the unit cell, so they
also work for grids that are rotated or sheared with respect to the x/y axes, which
the previous matrix based implementation could not do at all - `ebsd.gradientX`
raised an error unless a grid direction happened to lie along an axis. `calcGND`
additionally exists for hexagonal grids now; there simply was no hexagonal
implementation before.

`fill`, `smooth`, `interp` and `weightedBurgersVec` keep the class and the shape
they were given. Previously `fill` and `smooth` turned a plain `@EBSD` into an
`@EBSDsquare`, and `weightedBurgersVec` returned a result shaped like the grid
rather than like the input.

### Corrections Worth Knowing

- `gradientX` on a row aligned hexagonal grid divided by `dHex` where the neighbour
  distance is `sqrt(3)*dHex`, so hexagonal `curvature`, `calcGND` and the gradient
  based `weightedBurgersVec` were wrong by a factor 1.732 in one column of the
  tensor. Values on hexagonal maps change accordingly; square grids are unaffected
- `gridify` of a rotated hexagonal map silently placed several measurements on the
  same cell and kept only the last - 5.2% of a titanium map rotated by 20 degree. It
  now places cells by their lattice index and keeps the measured positions exactly
- `calcGrains(...,'removeQuadruplePoints')` merged the wrong boundary segments and
  destroyed real grain boundary - 0.21% of a forsterite map
- `merge` assigned rather than added its merge matrix in two of the six branches
  collecting the criteria, so a call stating several of them applied only some, and
  which ones depended on the order they were written in -
  `merge(grains,twinBoundary,'inclusions','maxSize',5)` left the twins unmerged.
  Every criterion is applied now, and a numeric value following an option name is no
  longer mistaken for a list of grain pairs
- `export_ang` of a square grid failed in the header with an unrecognized `dx`. It
  works again, and refuses a rotated grid, whose spacings the ang format cannot
  express
- `interp(ebsd,x,y)` with row vectors returned an object whose `length` reported 1,
  and dropped query points when the source was a gridded map

### Plotting EBSD Maps

EBSD and grain maps are drawn through three backends - `imagesc`, `surf` and
`patch`. An axis aligned square grid goes to `imagesc`, any other square grid to
`surf`, a hexagonal grid to `patch`, and inverse pole figure colors are precomputed
via spherical lookup tables. Only `patch` draws one unit cell per pixel, which is
what made large maps slow, so the routing may be overruled by `'backend'` and the
exact unit cells are still available by `'exact'`

```matlab
plot(ebsd,ebsd.orientations)                 % fast, the new default
plot(ebsd,ebsd.orientations,'exact')         % exact unit cells, as before
plot(ebsd,ebsd.orientations,'backend','patch')
```

The micron bar has been rewritten as a `@scaleBar` object - it follows the plotting
convention, rescales while zooming and takes options

```matlab
plot(ebsd,'Location','nw','SBBackgroundColor','k','SBLineColor','w','Length',50)
```

### Reference Frame Annotations

On top of the micron bar a box indicates how the specimen reference frame is aligned
on screen - an arrow for every axis with a component in the screen plane, a circled
dot or cross for the one pointing out of or into it, exactly as in the string form
of `@plottingConvention`. It follows the data when the map is reoriented, e.g. by
`setView`.

What used to be reserved to pole figures now happens on every spherical plot that is
not given in crystal coordinates as well - the axes of the reference frame are
annotated with the axes names of the frame the data lives in: X, Y, Z by default,
X1, Y1, Z1 for the measurement frame of the instrument, RD, TD, ND once the rolling
frame rules the session (see **Named Reference Frames** below). This includes
`@vector3d` and `@S2Fun` plots, `@sigmaSections` and `@pfSections`, spherical
densities as returned by `calcGBND` or `calcDensity`, and `@specimenSymmetry`. Plots
in crystal coordinates - `@Miller`, inverse pole figures, `@ipfSections`, color
keys, single crystal tensors - keep their Miller indices at the vertices of the
fundamental sector instead. Both are customized by the same `pfAnnotations`
preference that pole figures always used, and switched off per plot or for the
session

```matlab
pfAnnotations = @(varargin) text([vector3d.X,vector3d.Y],{'RD','ND'},...
  'BackgroundColor','w','tag','axesLabels',varargin{:});
setMTEXpref('pfAnnotations',pfAnnotations);
```

```matlab
plot(vector3d.rand(100),'noLabel')
plot(ebsd,ebsd.orientations,'refFrame','off')
setMTEXpref('showRefFrame','off')
```

### The Default Plotting Convention

The new default `y↓→x` is `plottingConvention.ij` - x to east, y to south and z into
the screen - as SEM images are displayed and nearly every EBSD import states anyway.
Pole figures are not affected, spherical plots align themselves with the hemisphere
they show. A `@plottingConvention` is stated as a string, each axis followed or
preceded by the direction it points to on screen

```matlab
plot(ebsd,'how2plot','y↑→x')      % also 'x←↑y', 'z⊙→x', ASCII 'y^->x'
```

Plotting conventions are carried by reference frames: data plotted the default way
follows the session's default frame, hence changing the default convention also
turns data imported before

```matlab
plotx2east                                             % turns all data
plottingConvention.default('y↑→x')                     % the same by a string
pC = plottingConvention.default; pC.east = yvector; pC.makeDefault
```

A convention belongs to a frame and never to a data object, so `how2plot` is read
only on every class but `@referenceFrame`. Data is aligned differently by drawing
one plot in another convention as above, by moving the session, or by moving the
data into a frame that carries its own convention - `ebsd.frame =
specimenFrame.rolling`.

### Named Reference Frames

Behind the conventions sits a new class `@referenceFrame` that answers "what
coordinate system is this data expressed in". A frame carries an identity, named
axes and the plotting convention its data is drawn in; `@crystalSymmetry` and
`@specimenSymmetry` delegate their frame data (crystal axes, `how2plot`) to the
frame they hold. Specimen frames come as named session instances

```matlab
specimenFrame.specimen      % the generic frame, axes X, Y, Z - the default
specimenFrame.measurement   % the instrument frame, axes X1, Y1, Z1
specimenFrame.rolling       % RD, TD, ND - RD north, TD west
specimenFrame.geological    % N, E, D
```

and any of them can take over the session by

```matlab
specimenFrame.rolling.makeDefault
```

after which maps, pole figures and the micron bar annotate RD / TD / ND and plot in
the rolling convention - no manual label definition needed. Every data class shows
the frame it lives in at the top of its display, e.g. `EBSD (Y1↓→X1)` or `PoleFigure
(TD←RD↑)`; a crystal frame displays its alignment (`X``a`) and the resulting
convention in crystal directions (`⊙c→a`).

Rotating data by an `@orientation` now moves it from the crystal to the specimen
frame (or back): the result adopts the new frame but never claims the orientation's
symmetry, and mixing frames raises an error instead of silently producing numbers in
an undefined coordinate system. Conventions loaded from `.mat` files are decided by
the container: an `@EBSD` or `@PoleFigure` applies the convention its positions were
saved with to the whole session, individual vectors keep theirs private. Scripted
environments that run many independent jobs in one session can restore the pristine
state by

```matlab
referenceFrame.reset
```

Data without any symmetry can now state the frame it lives in: the trivial group
carrying a frame is a first class citizen, obtained from a symmetry by `cs.stripSym`
or directly from a frame by

```matlab
crystalSymmetry(cF)    % the trivial group on the crystal frame cF
specimenSymmetry(sF)
```

Extrema and samples of a spherical function expressed in a crystal frame
- for instance the deliberately unsymmetrised boundary normal distribution of
  `calcGBND` - therefore come back as `@Miller` with proper crystal indices

```matlab
[value,pos] = max(gbnd)   % pos is a Miller now
```

Along the same lines the compatibility checks behind orientation products and
`@SO3Fun` arithmetic compare the reference frames the coordinates are expressed in,
rather than the symmetry groups: aligned crystal frames combine even when the groups
differ, a compatible frame transition is absorbed automatically, and a wrong sided
product - an orientation applied to data in specimen coordinates - is an error now
instead of a warning.

### Rotating a function drops a symmetry it destroys - now consistently

Rotating an `@SO3Fun` or an `@SO3VectorField` by a rotation which is not one of its
own symmetry elements destroys that symmetry, so the group is dropped and only the
reference frame kept. The twelve `rotate` methods implementing this had drifted into
three different tests for "is there a symmetry to lose", and they disagree for every
non centrosymmetric point group of order two - `2`, `m`, `-4` and friends.
Concretely

```matlab
cs  = crystalSymmetry('2',[1 2 3],[90 100 90]*degree);
odf = unimodalODF(orientation.rand(cs));
rot = rotation.byAxisAngle(vector3d(1,2,3),37*degree);
odf = rotate(odf,rot,'right');
```

warned and dropped the symmetry in `@SO3FunHarmonic`, and silently kept the
- by then false - claim of `2` symmetry in `@SO3FunComposition` and the
  `@SO3VectorField` classes. All of them now warn and drop, which is the correct
  behaviour: the rotated function really is no longer `2` symmetric. If you relied
  on the old silence, the symmetry was already wrong; a result that should keep its
  group has to be rotated by a symmetry element.

### Orientation products follow the same rule

`rot * ori` acts in the specimen frame and so can only destroy the specimen
symmetry; `ori * rot` acts in the crystal frame and destroys the crystal one. Both
now drop the group and keep the frame, through the very same helper. Previously the
product kept the group and merely warned, and the test for "is this a symmetry
element" was a quaternion dot above 0.99
- which is a rotation angle of 16.2 degree, so any rotation up to sixteen degrees
  passed as a symmetry element and not even the warning fired.

This was visible in Detection of Sample Symmetry, which rotates a sample by 15.6
degree in order to destroy its orthotropic symmetry deliberately. The claim of `222`
survived the rotation, the ODF estimated from those orientations was symmetrised
with it, and `centerSpecimen` then had nothing left to find: it returned the
identity, an error of the full 15.6 degree. It now recovers the rotation to 0.8
degree.

### A plotting convention belongs to a reference frame

There are exactly three ways to say how something should be aligned on screen, and a
plotting convention is now always a property of a reference frame rather than of a
data object

```matlab
plot(ebsd,'how2plot','y↑→x')       % this one plot
plottingConvention.default('y↑→x') % the whole session
ebsd.frame = specimenFrame.rolling % move the data to a named frame
```

The first of these is new. Assigning a convention to the data itself, `ebsd.how2plot
= 'y↑→x'`, used to attach a private copy of the session frame to that one object - a
frame that carried the session frame's name and axis labels, was indistinguishable
from it in every display, and then silently stopped following it. `how2plot` is
therefore read only on every class but `@referenceFrame`, where the convention
actually lives. Reading it is unchanged, and `ebsd.frame = []` still means "follow
the session again".

### Importing data no longer changes how the session plots

A file describes its own data, not your screen. Loading an `.mat` file, and
`mtexdata`, no longer repoint the session convention. An import may still state
**which frame** the data lives in - Oxford data lands in `specimenFrame.measurement`
with the axes `X1`, `Y1`, `Z1` - and a convention you pass yourself still applies,
since that is your choice and not the file's.

Documentation pages that want a particular alignment now say so, which they
previously inherited invisibly from `mtexdata`.

This also applies to `S2Fun.smiley`, which used to carry its own convention so the
face always read right - a page that shows it now declares
`plottingConvention.default('y↑→x')` like any other.

### Color Keys Say What They Are

Color keys used to display as MATLAB's dump of their properties, in which every
interesting one read `[1x1 crystalSymmetry]`. They now show the pair of reference
systems they map between in the header, the way an `@orientation` does, and below it
only the settings that distinguish them from a default key

```matlab
ipfKey = ipfColorKey (Titanium (Alpha) → y↓→x)
```

```matlab
  ipfDirection : (0,0,1)
  direction key: HSVDirectionKey
```

A directional color key additionally states which way round its colors run, written
in the axes of its frame - `⊙c→a` for a crystal key. That layout belongs to the
frame of the symmetry and not to the session.

The property `inversePoleFigureDirection` is called `ipfDirection` now, and
`'ipfDirection'` works as a plot option beside the old spelling

```matlab
plot(ebsd,ebsd.orientations,'ipfDirection',vector3d.X)
```

The long name keeps working as an alias, so existing scripts are unaffected.

### Approximation, Sampling and Clustering

Moving least squares approximation supports vector valued data, outlier detection,
smoothly varying support radii and Voronoi weights, and `@planarColorKey` turns any
pair of scalar properties into a color

```matlab
SO3F = SO3FunMLS(ori,values,'delta',5*degree,'detectOutliers')
cK   = planarColorKey(winter,'colorModel','white');
rgb  = cK.property2color(grains.longAxis,grains.aspectRatio);
```

### Tangent Spaces and Vector Valued Functions

A `@SO3TangentVector` stores the symmetries along with the rotation it is attached
to, and for `@SO3VectorFieldHarmonic` the switch between the left and the right
representation is performed directly on the harmonic coefficients. Arrays of vector
valued functions support `cat`, `reshape`, `permute`, `squeeze`, `transpose`,
indexing and assignment - which worked for `@SO3FunHarmonic` only and now works for
`@SO3FunHandle` and `@SO3FunRBF` as well. `@SO3VectorField` comes with the
arithmetic `+,-,.*,./` together with `dot` and `normSquare`, and a `@SO3FunRBF`
draws its pole figures, inverse pole figures and sections directly instead of
through a harmonic approximation.

### Syntax Changes

- `ebsd.CSList` is not a cell array anymore but an array of `@crystalSymmetry` and
  `@notIndexed` objects. In particular a not indexed phase can now carry a name and
  a color

```matlab
ebsd.CSList(1) = notIndexed('amorphous',[0.5 0.5 0.5])
```

- the constructors `quaternion`, `rotation` and `orientation` only accept the syntax
  `quaternion(a,b,c,d)`, `orientation(a,b,c,d,CS,SS)`. Use the named constructors
  `vector3d.byPolar(theta,rho)`, `orientation.byMatrix(M,cs)`, ... instead. Newly
  available are `rotation.byHomochoric`, `rotation.id`, `rotation.nan`,
  `rotation.rand` and `rotation.inversion`
- symmetries are compared on three levels - `cs1 == cs2` checks for the same object,
  `eqTol(cs1,cs2)` for the same Laue group and axes, and `sim(cs1,cs2)` for the same
  lattice with possibly different alignment of x, y, z
- `gB.V` returns the two end points of every boundary segment, the plain list of all
  vertices is `gB.allV`
- `multiplicity` now returns the number of symmetrically equivalent directions,
  fibres or misorientations - the multiplicity as the term is used
  crystallographically, e.g. `multiplicity(Miller(1,0,0,cs))` is 6 in `m-3m` and not
  8. It used to return the reciprocal quantity, the number of symmetry operations
  fixing the input, which contradicted its own help line. The two multiply to the
  order of the group, so the old value is `numSym(cs) ./ multiplicity(m)`. This
  affects `@Miller`, `@orientation` and `@fibre` alike

### Renamed and Removed

- `smooth(grains)` is `smoothBoundary(grains)` now, the old name forwards to the old
  behaviour and warns
- the spherical Bingham distribution `BinghamS2` has been renamed `@S2FunBingham`
  and is fitted by `S2FunBingham.fit(v)`
- `calcGBPD` has been superseded by `calcGBND`
- six EBSD interfaces have been retired to `obsolete/` - `loadEBSD_ACOM`,
  `loadEBSD_sor`, `loadEBSD_csv` and `loadEBSD_Oxfordcsv` as they were unused,
  `loadEBSD_hdf5` and `loadEBSD_h5oina` as they are covered by `loadEBSD_h5`
- `extern/kde` is called `kde1d` now as it used to shadow the `kde` of recent MATLAB
  versions

### Minor Additions

- `transform(ebsd,fun)` and `transform(grains,fun)` apply an arbitrary, not
  necessarily rigid, map to every position - to simulate an instrument distortion or
  to reproject a map
- `ebsd.lattice` is the one place that turns `ebsd.unitCell` and `ebsd.pos` into a
  lattice basis and a per pixel integer index, `ebsd.fixPos` repairs coordinates
  suffering from rounding, `gridify` takes `'rowMajor'` and `'columnMajor'` as well
  as `'unitCell'` to interpolate onto another grid, and a hexagonal grid is
  addressed in cube coordinates by `hex2cube` and `cube2hex`
- `find` on `@orientation`, `@quaternion` and `@vector3d` returns the closest point,
  the k closest points or all points within an epsilon neighborhood, together with
  their distances
- `sqrt`, `smooth` and `invRadon` on `@S2Fun`, the new class `@S2FunGrid`, and every
  `@S2Fun` carries a symmetry, hence a `CS`, a `SS` and a `how2plot`
- screw dislocations of a `@dislocationSystem` have proper Burgers vector lengths
  for hexagonal lattices
- `merge(grains,...,'maxPixel')` takes the mean orientation of the largest grain
  involved instead of averaging
- `doEulerStep(odf,vF,dt,'implicit')` provides an implicit Euler scheme for texture
  evolution
- new spherical Fourier transform based on the double Fourier sphere method, `NFSFT`
  is the default, bandwidths beyond 1023 are supported
- low level exponential and logarithm maps `expRight`, `logRight` on SO(3) and S2,
  arithmetic `+,-,.*,./` for `@SO3Kernel` and `@S2Kernel`, derivatives of `@S1Fun`
- new class `@progressCounter` for progress display, `crystalSymmetry.default` for
  fast default symmetries, `colorcet` perceptually uniform color maps and the flag
  `'zero2white'` for color ranges
- use UTF8 to display (11̅0) instead of (1-10). Requires a suitable font like Julia
  Monospace.

### Under the Hood

- a legend placed outside the axes is laid out by `@mtexFigure`, not by MATLAB,
  which used to leave its distance to the plot depending on how many times the
  figure had been resized. The distance is `'legendSpacing'`, e.g.
  `plot(cS,'colored','legendSpacing',30)`, or `setMTEXpref('legendSpacing',30)`
- an axes is shaped like the shadow its plot box casts on the screen, so that a
  `@crystalShape` no longer sits in a much too wide axes

- markers are drawn as scatter objects throughout, which is faster than the patches
  used before and keeps marker transparency on `print` and `exportgraphics`, where
  it used to be lost in every file format. Lines, i.e. the option `'edgecolor'`,
  remain patches
- the mex files are compiled for every platform on our continuous integration and
  attached to the release, `check_mex` downloads them from there and grain
  reconstruction falls back to a MATLAB Voronoi wherever a mex file is missing.
  `mex_install` reports which source failed to compile rather than failing quietly
- `.mat` files written by MTEX 5.11 load again - the vertex list of a
  `@triplePointList` and the `CSList` of a `@grainBoundary` came back unusable
- `ebsd('phaseName').orientations` carries the plotting convention of the map, and a
  `@specimenSymmetry` displays the convention it holds - `specimenSymmetry.default`
  is where the session wide default lives
- a note about an assumption an import had to make - the Euler correction, the
  `setting` of an EDAX file - is emitted as a warning instead of being printed to
  the error stream, where the command window painted it in the red of a failed
  import. Such notes carry an id, so `warning('off','MTEX:eulerCorrectionAssumed')`
  silences them
- documentation links printed to the command window resolve against a local
  `doc/html` where it is installed and against [the online
  documentation](https://mtex-toolbox.github.io) where it is not - a clone carries
  no generated html, and `web()` on a missing file did nothing at all, no page and
  no error. Line wrapping in the command window no longer breaks such a link apart,
  which it did for every link it ever touched
