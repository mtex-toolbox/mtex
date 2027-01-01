# Tests

`runTests` runs a tier. Every `check_*.m` in a tier folder is a test of that tier — adding
the file is all it takes to register it.

| tier | what belongs there | budget |
| --- | --- | --- |
| `core/` | the computational and algorithmic core, on synthetic or tiny data | **whole tier under 60 s** |
| `slow/` | real datasets, benchmarks, anything minutes-long | opt-in, not budgeted |
| `plotting/` | tests whose assertion is about a graphics object | opt-in, not budgeted |
| `lib/` | fixtures and generators, not tests | never collected |

`tests/` root is **not** collected. That is where a test goes when it cannot currently pass
or has not been converted yet (`SO3FunTests/test_convolution`); each carries a header saying
so. Also at root: `check_mtex` (runs the core tier), `check_mex` (an installer called from
`startup_mtex.m`, not a test) and `check_mexComplete` (the build gate in
`.github/workflows/build-mex.yml`).

## Before adding a test

Most bug fixes do not earn a new file. This folder reached 84 files at one per bug, about a
third asserting nothing. In order:

1. **Does it deserve a regression test?** Yes if the bug produced wrong numbers or a wrong
   shape **silently**. No if MATLAB or `checkcode` would have caught it — undefined
   variable, wrong argument count, missing field, stale docstring. Those are edits.
2. **Which file owns the subsystem?** See the map. Add a local `check<Thing>` subfunction
   there and call it from the driver, as `check_calcGrainsCases`, `check_gridify` and
   `check_boundaryChains` already do.
3. **Only if nothing owns it**, add a file — and put it in the map.

**A new test must fail on the unfixed tree.** Verify that, and say so in the commit message.

**`core/` is synthetic by default.** `mtexdata` dominates the runtime here. A 24×24
synthetic map catches shape, convention and ordering bugs as well as forsterite does — real
data needs a reason, or the test goes in `slow/`.

**Delete tests with their subject.** A vacuous assertion is worse than no test. Findings go
in the commit message or a GitHub issue, never a `.m` file parked in this folder.

## Running them

**Ask before starting any predefined test run** — `runTests` in any tier, `check_mtex`, or
an individual `check_*.m`. Targeted commands of your own through the bridge need no
permission.

- Iterating on a fix: the **one** owning file, through `docs/agents/matlab-bridge/`.
- Before committing: `runTests` once.
- `runTests('slow')` / `runTests('plotting')`: only after touching that subsystem.
- Never `runTests('all')` unattended.

## Ownership map

**Priority areas**, in order: anything depending on a **mex file**, **orientation
geometry**, then the **import → grain reconstruction** route. When the core tier runs over
budget, trim from outside these first.

| subsystem | owning test |
| --- | --- |
| orientation `log`/`exp`, tangent spaces | `core/check_logReference` |
| rotation representations (Euler, axis–angle, matrix, Rodrigues) | `core/check_eulerquat` |
| homochoric coordinates | `core/check_homochoric` |
| misorientation distance, antipodal flag | `core/check_antipodalDistance` |
| fundamental region projection, and that the Voronoi cells of orientations fill the region; the Euler angle region is complete; `equispacedSO3Grid` leaves no gap and its lookups agree with the full search | `core/check_fundamentalRegion` |
| plotting grids of a `sphericalRegion` — that they cover it, stay inside it, and split into hole-free strips | `core/check_plotS2Grid` |
| `orientation/find`, k-nearest and epsilon | `core/check_find` |
| orientation embedding | `core/check_embedding` |
| symmetry comparison, `eqTol`/`sim` | `core/check_symmetryCompare` |
| reference frames: symmetry→frame delegation, frame transitions, `ensureCS` compatibility, and that a crystal-framed derivative (`fundamentalSector`, IPF colors) does not follow the session convention | `core/check_referenceFrame` |
| `vector3d` construction and shape contract | `core/check_vector3d` |
| crystal axes, `X\|\|a` / `X\|\|a*` alignment, EDAX frame | `core/check_crystalAxes` |
| `Miller`, crystal directions, hkl↔uvw | `core/check_Miller` |
| **every mex binary's functional behaviour** | `core/check_mexFunctions` |
| mex build completeness | `check_mexComplete` (root) |
| **EBSD import**, text formats (.ctf, .ang) and the Oxford binary pair (.cpr/.crc) | `core/check_ebsdImport` |
| **EBSD import**, HDF5 and multi-scan files | `slow/check_ebsdImportH5` |
| **EBSD export**, text formats and round trips | `core/check_ebsdExport` |
| **EBSD export**, HDF5 into a copy of the reference file | `slow/check_ebsdImportH5` |
| `EBSD` object: construction, `display`, `loadobj`, `interp` | `core/check_ebsd` |
| EBSD grid geometry, `unitCell`/`lattice.ij`, `dynProp`, and `EBSD/transform` | `core/check_ebsdGrid` |
| the spatial transform algebra: compose, invert, evaluate | `core/check_spatialTransform` |
| fitting a spatial transform, and the robust solver behind every class | `core/check_spatialTransformFit` |
| `@mapImage` geometry: derived `pos`, `pos2ind`, `interp`, cropping, relayout | `core/check_mapImage` |
| `mapImage/plot` — the two backends, that an image draws where the map says it is, and that it faces the way its frame asks | `plotting/check_mapImagePlot` |
| `xcfShift` — the sign of the measured displacement, sub-pixel accuracy, and the peak as a weight | `core/check_xcfShift` |
| the TrueEBSD workflow end to end, and that settings left at `'auto'` are measured rather than guessed | `slow/check_trueEbsd` |
| spatial shift (`plus`/`minus`) of EBSD, grains, boundaries, triple points | `core/check_spatialShift` |
| `EBSD/gradient`, KAM | `core/check_gradient` |
| `gridify` on real data | `slow/check_gridify` |
| `calcGrains` | `core/check_calcGrainsCases` |
| `calcGrains` on 3d voxel data, `grain3d` from voxels | `core/check_calcGrains3d`, real data in `slow/check_calcGrains3dData` |
| `grain3d` boundary smoothing, reduce, refine, `nodeType` | `core/check_boundary3d` |
| `grain2d/merge` argument dispatch | `core/check_grainMerge` |
| grain boundary walk order | `core/check_boundaryChains` |
| `chainOrder` mex vs MATLAB | `core/check_chainOrder` |
| Voronoi / Delaunay backends | `core/check_jcvoronoi` |
| pseudo symmetry cleanup | `core/check_cleanUpPseudoSym` |
| grain boundary smoothing | `core/check_boundaryChains` (order/topology) + `core/check_gbnd` (the ebsdId seam) |
| grain boundary normal distribution, 2d | `core/check_gbnd` |
| grain boundary normal distribution, 3d | `slow/check_gbnd3d` |
| quadruple point merging | `slow/check_removeQuadruplePoints` |
| 3d grains, face orientation | `slow/check_orientFaces` |
| convolution, all type pairs | `core/check_convolution` |
| S2 vector fields — `dot` and `angle` in every representation | `core/check_S2VectorField` |
| SO3 vector fields — tangent spaces, curl, div, antiderivative, rotate, quadrature | `core/check_SO3TangentVectors` |
| SO3 vector field approximation — `interpolate`, `SO3VectorFieldRBF` | `slow/check_SO3VectorFieldApprox` |
| `rotate` on `SO3Fun` subclasses | `core/check_SO3FunRotate` |
| `SO3FunBingham`, `SO3FunCBF` — improper symmetries, several components: `eval`, `calcFourier`, `discreteSample` | `core/check_SO3FunEval` |
| kernel halfwidth | `core/check_kernelHalfwidth` |
| ODF gradients | `core/check_odfGrad` |
| child ODF of a parent ODF, with a variant selection | `core/check_transformODF` |
| axis distribution, and the `minAngle`/`maxAngle` window | `core/check_axisDistribution` |
| `volume`, `fibreVolume` — the region as the union of the symmetric copies of the ball or the tube; `fibre/angle` with both symmetries; the reuse of an `equispacedSO3Grid` about another center | `core/check_volume`, every case in `slow/check_volumeFull` (both through `lib/checkVolumeCases`) |
| `fibre/angle`, `fibre/symmetrise`, `fibre/multiplicity` — the fibre as every pair of images of h and r under the point groups, the improper elements included | `core/check_fibreSymmetry` |
| `optimalSample` on SO(3) and on S2 — that the L-BFGS memory is used, weights on the simplex | `core/check_optimalSample` |
| Clebsch–Gordan coefficients | `core/check_clebschGordan` |
| Wigner D, and the `'kernel'` option against the harmonic transform; `SO3FunHarmonic` evaluation and quadrature with symmetries against the same coefficients without | `core/check_WignerD` |
| `calcDensity` edge cases | `core/check_calcDensityEmpty` |
| S2 kernel normalization | `core/check_S2KernelNormalization` |
| `S1Fun` arithmetic | `core/check_S1Fun` |
| `S1Fun/plot` options | `plotting/check_S1FunPlot` |
| MLS functions (`S2FunMLS`, `SO3FunMLS`, their base `MLSFun`): every evaluation mode, construction routes, neighborhoods of strongly varying size | `core/check_MLSFun` |
| MLS subsampling, on S2 and on SO(3) with crystal symmetry | `slow/check_MLSSubsample` |
| `radon` options | `core/check_radonOptions` |
| RBF approximation, every route into it | `slow/check_SO3FunRBFApproximation` |
| **pole figure import**, the text formats under `data/PoleFigure` | `core/check_poleFigureImport` |
| `calcPoleFigure` superposition | `core/check_calcPoleFigureSuperposition` |
| pole figure → ODF inversion | `slow/check_poleFigureInversion` |
| tensor factories, `tensor` constructor arguments | `core/check_tensorFactories` |
| `EinsteinSum` contraction semantics, self traces, tensor array alignment | `core/check_EinsteinSum` |
| which object owns `how2plot`, and that setting it does not leak into a shared symmetry | `core/check_plottingConventionOwnership` |
| `calcTensor` averaging | `slow/check_meanTensor` |
| ODF export interfaces | `core/check_odfExport` |
| `holdOn`/`holdRelease` semantics | `core/check_holdGuard` |
| `setMTEXpref`/`getMTEXpref` round trip | `core/check_mtexPref` |
| command window text wrapping, hyperlink integrity | `core/check_wraptext` |
| the layout arithmetic itself — grid, aspect ratio, reserved bands, all four colorbar and legend sides — no figure involved | `core/check_mtexLayout` |
| `mtexFigure` colorbars: which side they sit on, and how many are drawn | `plotting/check_colorbarLocation` |
| micron bar, reference frame indicator | `plotting/check_scaleBar` |
| polar histogram of directions, `setView` on a polaraxes | `plotting/check_polarHistogram` |
| `'arrow'` option of `vector3d/scatter` (e.g. `plotIPDF`) | `plotting/check_arrowPlot` |
| `grain2d/quiver` - arrow anchoring, center markers, head size | `plotting/check_grainQuiver` |
| overlays on a map (crystal shapes, S2Fun) sit on the viewer's side | `plotting/check_mapOverlays` |
| spherical axes labels | `plotting/check_sphericalAxesLabels` |
| how many axes a spherical plot spans, and which of them data added with `hold on` reaches | `plotting/check_hemispherePlots` |
| which cell of a multiplot a plot lands in after `nextAxis` | `plotting/check_nextAxis` |
| what a figure has to satisfy for MATLAB's publish to capture it: fits the screen, reserves its decoration bands, follows a resize, prints as it looks | `plotting/check_publishedFigure` |
| color scale options | `plotting/check_logColorScale` |
| plots leave hold state untouched | `plotting/check_holdStatePlots` |
| EBSD map plot backends (patch/imagesc/surf), per-pixel shape contract | `plotting/check_ebsdMapBackends` |


## Fixtures

`lib/EBSDGrainBenchmark` generates synthetic maps with ground truth in `prop.trueGrainId`;
`lib/scoreGrainBenchmark` scores a reconstruction against it.
`benchmarkData/grainReconstructionReference` holds the topology snapshot for
`slow/check_grainReconstructionBenchmark`. Its `'update'` mode rewrites that file — check
that the hand-written provenance comments survive.
