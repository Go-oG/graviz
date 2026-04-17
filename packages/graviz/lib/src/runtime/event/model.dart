enum EventSource { userInput, interaction, internal, program, unknown }

enum FilterOperator {
  eq,
  notEq,
  gt,
  gte,
  lt,
  lte,
  between,
  inSet,
  notSet,
  contains,
  custom,
}

enum EventPhase { capture, target, bubble }
