# Common Mark Fields

This document describes fields shared by multiple Marks. The Fields section of each Mark document lists only fields unique to that type.

Individual Marks may override field defaults or preconfigure fields in named constructors. Refer to the corresponding constructor for the exact available parameters and defaults.

## Base Fields

| Field | Type and Typical Default | Description |
| --- | --- | --- |
| `encoders` | `List<Encoder<D>>`, usually required | Maps data to position, series, style, opacity, size, and other visual channels |
| `dataProvider` | `DataProvider<D>`, usually required | Data source used by the Mark; some named constructors create it automatically |
| `transforms` | `List<MarkTransform>?` | Mark transforms such as stacking, normalization, filtering, and aggregation, applied before drawing |
| `animation` | `AnimationSpec?` | Enter, update, and exit animations; some Marks provide specialized default animations |
| `backgroundColor` | `Color?` | Background color of the Mark view |
| `clip` | `bool`, defaults to `true` | Whether to clip content outside the plot area |
| `coordId` | `String?` | ID of the bound coordinate system |
| `id` | `String?` | Mark ID; generated automatically when omitted |
| `label` | `DataLabel?` | Data label configuration |
| `tooltip` | `Tooltip?` | Tooltip configuration |
| `expectedStyleType` | `StyleType` | Expected style type; the specific default depends on the Mark |
| `seriesSpecDims` | `List<Dim>`, empty by default | Dimensions used to infer series keys when `Dim.series` is not explicitly encoded |
| `stateResolver` | `StateResolver` | Resolves styles for normal, highlighted, selected, and other interaction states |

## Shape and Outline Fields

The following fields are available on Marks that support the corresponding capabilities.

| Field | Type and Typical Default | Description |
| --- | --- | --- |
| `dash` | `List<double>`, empty by default | Dash pattern of the Shape outline, for example `[4, 2]` |
| `lineStyle` | `LineStyle`, defaults to `NormalLineStyle` | Join, step, or curve style of the Shape outline |
| `shapeBuilder` | `ShapeBuilder?` | Overrides the default Shape-building process |

## Common Path Mark Fields

The following fields are shared by `PathMark`, `LineMark`, and `AreaMark`.

| Field | Type and Default | Description |
| --- | --- | --- |
| `disDiff` | `double`, defaults to `2` | Distance-difference parameter in the path configuration, reserved for path-rendering strategies |
| `shaderRectMode` | `ShaderRectMode`, defaults to `plot` | How the gradient region is calculated |
| `connectNull` | `bool`, defaults to `false` | Whether to continue connecting across null values |
| `closed` | `bool?` | Whether to force the path closed; when omitted, a complete polar coordinate system closes automatically |

## Direct Position Fields

The following fields are shared by Marks that support direct positioning, including `RectMark`, `ShapeMark`, `TextMark`, `LineXMark`, and `LineYMark`.

| Field | Type | Description |
| --- | --- | --- |
| `xGetter` | `Num Function(D, int)?` | Directly obtains the x coordinate and takes precedence over the x position encoding |
| `yGetter` | `Num Function(D, int)?` | Directly obtains the y coordinate and takes precedence over the y position encoding |

## Common Range Mark Fields

The following field is shared by `RangeMark`, `RangeXMark`, and `RangeYMark`.

| Field | Type and Default | Description |
| --- | --- | --- |
| `cornerRadius` | `double`, defaults to `0` | Corner radius of the region |

## Common Reference Line Mark Fields

The following field is shared by `LineXMark` and `LineYMark`.

| Field | Type and Default | Description |
| --- | --- | --- |
| `bandOffset` | `double`, defaults to `0` | Relative offset within the current Band; the exact zero position depends on the reference-line direction |

## Common Directional Mark Fields

The following fields are shared by `LinkMark` and `VectorMark`.

| Field | Type and Default | Description |
| --- | --- | --- |
| `arrow` | `bool` | Whether to draw an arrow at the endpoint; the default depends on the Mark |
| `arrowSize` | `Num`, typically `Num.percent(0.4)` | Arrow size, either in fixed pixels or as a proportion of the line-segment length |
