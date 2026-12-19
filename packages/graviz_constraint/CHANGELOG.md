## Unreleased

* Added `MotionLayout`, `MotionScene` and `MotionController` for transitions between named constraint sets, progress control, reverse playback and interruption handling.
* Added intermediate constraint sets, relative position and transform keyframes, standalone timeline sampling and animation adapters for marks and graphs.
* Added a three-state MotionLayout demo and interaction tests in `examples`.
* Added automatic wrapping and grid alignment for Flow, visibility control for Group and content positioning for Placeholder.
* Added `ConstraintSet`, `ConstraintHelper` and methods to clear constraints by anchor or axis.
* Added `ConstraintPanel` and `ConstraintChild` with widget measurement, text remeasurement and baseline alignment.
* Made wrap participation configurable per axis and fixed `matchParent` sizing with tight constraints, wrapping parents and oversized margins.
* Shared helper resolution across marks and graphs and filtered out edges connected to hidden nodes.

## 0.0.2

* Added a circular `ConstraintPanel` example and documented anchor directions, margins and constraint strength.

## 0.0.1

* Added a Cassowary constraint solver, Graviz layout integration and parent measurement.
