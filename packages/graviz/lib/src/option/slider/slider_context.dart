import 'dart:ui';

import 'package:graviz/graviz.dart';

enum SliderPart { track, selection, startHandle, endHandle }

class SliderStyleContext {
  final SliderSpec spec;
  final SliderState state;
  final SliderPart part;
  final SliderVisualState visualState;
  final Rect rect;
  final PaintStyle fallback;

  const SliderStyleContext({
    required this.spec,
    required this.state,
    required this.part,
    required this.visualState,
    required this.rect,
    required this.fallback,
  });
}

class SliderBuildContext {
  final SliderSpec spec;
  final SliderState state;
  final Rect trackRect;
  final Rect selectionRect;
  final Rect startHandleRect;
  final Rect endHandleRect;
  final SliderPart? hoveredPart;
  final SliderPart? activePart;

  const SliderBuildContext({
    required this.spec,
    required this.state,
    required this.trackRect,
    required this.selectionRect,
    required this.startHandleRect,
    required this.endHandleRect,
    required this.hoveredPart,
    required this.activePart,
  });

  SliderVisualState visualStateOf(SliderPart part) {
    final enabled = spec.isScrollbar ? state.scrollEnabled : state.zoomEnabled;
    if (!spec.interactive || !enabled) {
      return SliderVisualState.disabled;
    }
    if (activePart == part) {
      return SliderVisualState.active;
    }
    if (hoveredPart == part) {
      return SliderVisualState.hovered;
    }
    return SliderVisualState.normal;
  }

  Rect rectOf(SliderPart part) => switch (part) {
    SliderPart.track => trackRect,
    SliderPart.selection => selectionRect,
    SliderPart.startHandle => startHandleRect,
    SliderPart.endHandle => endHandleRect,
  };

  PaintStyle styleOf(SliderPart part, {PaintStyle? style, SliderStyleResolver? styleResolver}) {
    final visualState = visualStateOf(part);
    final fallback = style ?? _fallbackStyle(part, visualState);
    return styleResolver?.call(
          SliderStyleContext(
            spec: spec,
            state: state,
            part: part,
            visualState: visualState,
            rect: rectOf(part),
            fallback: fallback,
          ),
        ) ??
        fallback;
  }

  PaintStyle _fallbackStyle(SliderPart part, SliderVisualState visualState) {
    if (part == SliderPart.track) {
      return const PaintStyle.fill(fillColor: Color(0x1A1F2937));
    }
    if (part == SliderPart.selection) {
      if (spec.isScrollbar) {
        return switch (visualState) {
          SliderVisualState.normal => const PaintStyle.fill(fillColor: Color(0x8A64748B)),
          SliderVisualState.hovered => const PaintStyle.fill(fillColor: Color(0xA664748B)),
          SliderVisualState.active => const PaintStyle.fill(fillColor: Color(0xCC475569)),
          SliderVisualState.disabled => const PaintStyle.fill(fillColor: Color(0x4064748B)),
        };
      }
      return switch (visualState) {
        SliderVisualState.normal => const PaintStyle.fill(fillColor: Color(0x332288FF)),
        SliderVisualState.hovered => const PaintStyle.fill(fillColor: Color(0x442288FF)),
        SliderVisualState.active => const PaintStyle.fill(fillColor: Color(0x552288FF)),
        SliderVisualState.disabled => const PaintStyle.fill(fillColor: Color(0x1A64748B)),
      };
    }
    return switch (visualState) {
      SliderVisualState.normal => const PaintStyle(
        strokeColor: Color(0xFF2288FF),
        strokeWidth: 1,
        fillColor: Color(0xFFFFFFFF),
      ),
      SliderVisualState.hovered => const PaintStyle(
        strokeColor: Color(0xFF1677E8),
        strokeWidth: 1.5,
        fillColor: Color(0xFFFFFFFF),
      ),
      SliderVisualState.active => const PaintStyle(
        strokeColor: Color(0xFF0F62C9),
        strokeWidth: 2,
        fillColor: Color(0xFFFFFFFF),
      ),
      SliderVisualState.disabled => const PaintStyle(
        strokeColor: Color(0x8064748B),
        strokeWidth: 1,
        fillColor: Color(0x80FFFFFF),
      ),
    };
  }
}

class SliderActionContext {
  final SliderSpec spec;
  final Coord coord;
  final AxisDim? _visualDirection;
  final SliderState state;
  final SliderActionPhase phase;
  final SliderPart part;
  final NormalizedRange targetRange;
  final Offset localPosition;

  AxisDim get visualDirection => _visualDirection ?? spec.direction;

  const SliderActionContext({
    required this.spec,
    required this.coord,
    AxisDim? visualDirection,
    required this.state,
    required this.phase,
    required this.part,
    required this.targetRange,
    required this.localPosition,
  }) : _visualDirection = visualDirection;
}
