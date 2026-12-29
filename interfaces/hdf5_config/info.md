# Writing a config

Every entry below a block with `"multiple": true` - the phase list of `cs` -
must match exactly **one** data set per phase. The number of phases is not
taken from the file, it is implied by the number of matches, so a regex like
`"Symmetry$|LGsymID"` that hits two data sets of the same phase silently
doubles the phase list and shifts the phase ids of the map.

## Where an entry is searched

An entry states its `mode`, which decides what its `value` is matched against:

| mode | searched below | matched against |
| --- | --- | --- |
| `absolute` | - | the full path, literally |
| `search_root` | the enclosing `key` | the full path |
| `search_free` | the group *containing* the data set | the full path |
| `search_set` | the selected data set | the path **relative** to it |

`search_free` is the one to reach for a value stored next to the data set
rather than inside it - EDAX keeps the step size in a `Sample` group beside
`EBSD`, Oxford states it in the `EBSD` header even for its processed version.

`search_set` is the only mode that can tell two data sets apart that live in
the same group, which is what Oxford needs: `/1/EBSD` and
`/1/Data Processing` are two versions of one map and both sit under `/1`.
Because it matches relative paths it also anchors exactly - `"^/Header$"` is
the header of the data set and not the header of every analysis stored inside
it.

The `ebsd` `key` may offer several alternatives, and their order is the
preference order: with `"/Data Processing$|/EBSD$"` a file holding both lists
the processed version first and imports it unless the other one is asked for.
An `additions` block may carry an `exclude` list of regular expressions over
the property names, for per pixel data sets that are read some other way and
would otherwise come back as duplicated properties.

`additions` turns every per pixel data set of its `group` into a property of
the map, descending into subgroups and prefixing their field names with the
subgroup name. Its `group` may be a list, in which case the first entry is the
data set's own group and every further one is a different analysis of the same
map site: an Oxford file records the EDS element maps under `/<site>/EDS/Data`,
next to and not inside the EBSD data set. A further group is only imported if
it holds one value per pixel of the map - a coarser EDS raster is not a
property of this map - and should be marked `"optional": true`, since a file
that only holds EBSD must still import.

Metadata is a separate matter: every top-level category besides `ebsd` lands
under `ebsd.opt.<category>`, which is where the `eds` block puts the EDS header
(beam voltage, detector geometry, channel width) - `electron_image` works the
same way. A category whose `key` is `optional` is skipped when the file does
not hold the group.

# Bruker

Euler vs. Map Coordinate system:
/EBSD/Header/Coordinate Systems/ESPRIT Coordinates -> image
/EBSD/Header/Coordinate Systems/ID                 -> Id
id = 5 --> rotation Y, 180


Crystal vs. Cartesian Coordinate systeme:
c||z, x||a*
b in yz ebene -> x⟂b -> 

/EBSD/Header/Phases/1/Setting  intern numeration of space group




how2plot:
| ->x
V
y

# EDAX

Euler vs. Map Coordinate system:
/EBSD/Header/Coordinate System/ID
setting 1:  225  180  135
setting 2:  135  180  225
setting 3:  270  180   90 
setting 4:  180  180  180
in setting 1,2 is SEM View / how2plot x->south, y->east
in setting 3,4 is SEM View / how2plot x->east, y->south

Crystal vs. Cartesian Coordinate systeme:
/EBSD/Header/Cartesian Alignment -> almost MTEX syntax

usually not MTEX default, i.e., x||a for trigonal and hexagonal

If "Cartesian Alignment" is missing the config falls back to the option
"EDAX", which is the very same convention the .ang / .osc interfaces use:
x||a for triclinic, trigonal and hexagonal lattices, MTEX default otherwise
(see geometry/@crystalSymmetry/private/calcAxis.m). The .edaxh5 and EMSphInx
configs use "EDAX" unconditionally since those files do not state their
alignment.


# Oxford

A map may be stored twice, as recorded under `/<n>/EBSD` and as cleaned up by
the vendor software under `/<n>/Data Processing`. Both are offered as data
sets. They share the very same `Data/Euler` and `Data/Phase` - what the
processing adds is the derived `Analyses` groups, a reduced set of per pixel
properties and a specimen orientation.

The processed version stores no `Data/X`, `Data/Y` and no step size of its
own, hence `position` is built from the step size in the `EBSD` header for
both versions - which is exact, every Oxford map seen so far satisfies
`X Cells * Y Cells == numel(Phase)`.

## Euler vs. Map Coordinate system

The [H5OINA specification](https://github.com/oinanoanalysis/h5oina/blob/master/H5OINAFile.md)
names five frames and defines `Data/Euler` as the orientation of the crystal
(CS2) to the **sample surface (CS1)**.

`Header/Specimen Orientation Euler` is **not** the correction MTEX needs. The
spec defines it as the orientation of sample-surface (CS1) to *sample-primary*
(CS0), where CS0 is a frame the user picks - RD/TD/ND for a rolled sheet,
foliation/lineation for a rock. MTEX has no notion of a second specimen frame,
and `ebsd.EulerCorrection` means Euler -> **map**, so this field is
deliberately not read. Reading it used to make an import depend on whether
somebody had opened the file in AZtec Crystal and typed a sample-primary
frame: it is mandatory in the `EBSD` header, where it has been zero in every
file seen so far, and optional under `Data Processing`, where AEVJ1_anon
carries (30, 45, 20) degree. That is why the two data sets of AEVJ1_anon used
to disagree by 66 degree although their `Data/Euler` are byte identical.

The correction that *is* applied has two parts, `Rx(180) * Rz(angle)`, built
by the `map_correction` formatter `scanRotation`.

The flip about x holds for every file. CS1 is right handed with Z1 pointing
out of the surface, while a map with x east and y south has its z pointing
into it.

The angle is `Header/Scanning Rotation Angle`, spec'd as the *"angle between
the specimen tilt axis and the scanning tilt axis"* - the in plane turn of
the scan against CS1. Across the 18 Oxford files at hand it is pi for 12 and
0 for 6 (`Cu_Al_NSs Cu Ref AD`, the four `BenWorkshop` Mg / Ti6246 maps). A
`NaN` means "unknown" and is taken as 0. With pi, the usual case, the
correction is a rotation by 180 degree about y: X1 west, Y1 south, Z1 out of
the screen - the frame the AZtec user guide draws for this scan direction.
The `.ctf` and `.crc` interfaces state no angle and assume exactly this, see
`applyEulerCorrectionFixed`.

It is read with `search_free` anchored at `/EBSD/Header/...`, not with
`search_set`: `Data Processing/Header` does not repeat the angle, and the two
versions of a map must not end up in different frames.

The per pixel `Data/Pattern Center X` and `Data/Detector Distance` say the
same as the angle (discussion #2636): the pattern centre origin is the bottom
left corner of the pattern, so PCX grows along X1 and the detector distance
grows along Y1. In all 13 local files that store them PCX falls from left to
right and the distance grows from top to bottom when the angle is pi, and
both reverse for the one file with 0. The exception is `copper29.h5oina`, see
below.

`oli_test.ctf` and `oli_test.h5oina` in `publications/23_JeanSebastian/Archive`
are the one map that exists in both formats (`AcqE1/2/3 = 0` and `Specimen
Orientation Euler = 0`, i.e. CS0 = CS1). Their imports agree to 1.1e-4
degree, the float32 against text precision.

Z1 pointing out of the surface is confirmed by the traces of coherent twin
boundaries, which have to lie in the twin plane: with Z1 into the surface they
do not, in fcc metals, magnesium and calcite, for the angle pi and for 0. What
this does **not** settle is the sign of the angle: every value seen so far is
0 or pi, which are their own inverses. A `Tilt Axis` other than 0 has not been
seen either.

## A turned camera

AZtec finds the orientation of the crystal against the detector (CS3) and
turns it into CS1 by `Header/Detector Orientation Euler` (CS3 -> microscope)
and the tilt of the specimen. If this calibration is wrong, all Euler angles
of the file are turned by one common rotation, and the scan rotation does not
show it.

A camera the tilted surface faces has its horizontal axis along the tilt axis.
`cameraAzimuth` is the angle between the two about Z1. It is below 5 degree in
all Oxford files at hand, for transmission as well as for reflection, except in
`copper29.h5oina` (Zenodo 16902083) with 88.4 degree. There the {111} traces
of the twin boundaries are 90.5 +- 0.4 degree off, the band contrast depends on
the crystal direction along the stated camera, and PCX varies along the wrong
map axis, while the electron images show the specimen tilted about the axis
the header states.

`loadEBSD_h5` reports an angle above 10 degree and does not apply it: a
specimen tilted about y with a `Tilt Axis` of 0 in the header would give the
same angle, and its Euler angles would be right.

## The traditional Oxford formats, ctf and crc/cpr

Not hdf5, but the same vendor and the same question, and the conclusions
differ - so they are recorded here next to the h5oina reasoning rather than
being rediscovered.

`.ctf` states `AcqE1/2/3` and `.cpr` an `[Acquisition Surface]` section with
`Euler1/2/3`, both in degree. These are one and the same quantity, the rotation
from CS1 to CS0, and the same as h5oina's `Specimen Orientation Euler`. What
differs is the frame of the Euler angles: CS1 for `.crc` and `.h5oina`, CS0 for
`.ctf`, whose header says *"Euler angles refer to Sample Coordinate system
(CS0)!"*. Two maps exported both ways show it:

| map | surface | `.ctf` against `.crc` |
| --- | --- | --- |
| `MEA_ZrB2_60CR_1`, AZtec 2023 | (0, -90, 0) | turned by the surface, -90 degree about x, to 0.005 degree |
| `EDXLMDTi64_alpha`, AZtec 2019 | (-90, 0, 0) | the same angles to 1e-4 degree |

So `loadEBSD_ctf` undoes the tilt, the second and third angle, before the 180
degree about y, and leaves the first one, a rotation about the surface normal
(`private/ctfCorrection.m`, which `exportEBSD_ctf` undoes). The two maps also fit
another reading: only the newer AZtec converts the angles, but by all three. A
pair from a recent AZtec with a non zero first angle would decide.
`loadEBSD_crc` applies nothing. Both report a surface other than zero, except
for `'wizard'`, for an explicit `'EulerCorrection'` and under
`generatingHelpMode`.

Neither format appears to state anything like `Scanning Rotation Angle`. The
`.ctf` header carries `TiltAngle` and `TiltAxis` but nothing for the turn of the
scan, so the angle of 180 degree has to be assumed there.

Crystal vs. Cartesian Coordinate systeme:
??? seems to be default MTEX convention x||a* z||c


# ThermoFisher



Crystal vs. Cartesian Coordinate systeme:
default MTEX convention x||a* z||c
