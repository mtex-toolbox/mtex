MTEX
=====
![](https://img.shields.io/github/languages/top/mtex-toolbox/mtex)&nbsp;
![](https://img.shields.io/github/v/release/mtex-toolbox/mtex)&nbsp;
[![contributions welcome](https://img.shields.io/static/v1.svg?label=Contributions&message=Welcome&color=0059b3&style=flat-square)](https://github.com/mtex-toolbox/mtex/blob/master/CONTRIBUTING.md)&nbsp;
![](https://img.shields.io/github/repo-size/mtex-toolbox/mtex)&nbsp;
![](https://img.shields.io/github/downloads/mtex-toolbox/mtex/total)&nbsp;
![](https://img.shields.io/github/contributors/mtex-toolbox/mtex)&nbsp;

MTEX is an open source MATLAB toolbox for crystallographic texture
analysis. Its main features are

* crystal geometry, symmetries, Miller indices
* orientation maps, e.g. from EBSD, transmission EBSD
* diffraction pole figures, e.g. from XRD, synchrotron, neutron
* ODF reconstruction from pole figures or individual orientations
* grain reconstruction from orientation maps
* grain boundary analysis
* orientation distribution analysis
* elastic and plastic deformations
* texture simulation and texture evolution
* publication ready plots
* batch processing of many data sets

In contrast to many other software

* it has no graphical user interface
* it is not restricted to any particular EBSD or XRD device
* is completely customizable
* does support all crystallographic point groups (not only Laue groups)

More detail can be found in the [documentation](http://mtex-toolbox.github.io/documentation.html).

Using an AI assistant?
======================

Language models generally learned MTEX from material written for MTEX 5.x and will produce
outdated code — much of which still runs, but silently does something else. Paste
[`MTEX_for_LLMs.md`](MTEX_for_LLMs.md) into your chat first; it lists every syntax and
concept that changed in MTEX 6.0, 6.1 and 7.0.

Installation and requirements
=============================

MTEX requires MATLAB R2022b or later and comes with binaries from the
[NFFT](https://www-user.tu-chemnitz.de/~potts/nfft/). No further toolbox is
needed. With the Statistics and Machine Learning Toolbox nearest neighbour
searches run faster, and the options `calcCluster(...,'method','matlab')`,
`'lsqlin'` of the RBF approximation and the optimal subsampling of `S2FunMLS`
use the Statistics and Machine Learning and the Optimization Toolbox.

To install proceed as follows:

1. download and extract the zip file to an arbitrary folder
2. start MATLAB (R2022b or newer)
3. change the current folder in Matlab to the folder where MTEX is installed
4. type `startup_mtex` into the command window
5. click one of the menu items to import data or to consult the documentation

Contributing
============

Since MTEX is open source we are happy about any kind of contribution. In
order suggest bug fixes, new features or improved documentation to MTEX
proceed as follows:

1. fork the MTEX repository to your personal GitHub account
2. clone it on your local computer
3. apply your changes
4. push your changes to your personal GitHub account
5. create a pull request to MTEX/development

Note, that when cloning MTEX the binaries in `mtex/mex` and `mtex/extern/nfft`
are not included but must be copied from an zip-file based installation as
explained above.

License
=======

MTEX is free software: you can redistribute it and/or modify it under the terms
of the GNU General Public License as published by the Free Software Foundation,
either version 3 of the License, or (at your option) any later version. See
`COPYING.txt` for the text of the license.

The code in `extern` and a few other files come from other authors and carry
their own license notice.
