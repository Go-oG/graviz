# DensityMark

## Purpose

`DensityMark` uses kernel density estimation (KDE) to transform raw samples into density contours and draws them as filled areas. It can generate probability density plots, or violin plots grouped by category and series.

The data type of this Mark is fixed to `Map<String, Object?>`. `kdeTransform` first generates density fields, after which `encoders` should read the x, y, and optional series fields from the transformed results.

## Basic Usage

1. Specify the numeric field to estimate in `kdeTransform.fields`
2. Name the output fields with `asFields`
3. Read those output fields in the x and y encodings
4. For grouped densities, set `groupBy` and retain the grouping field in a series encoding

## Fields

Only fields unique to `DensityMark` are listed below. See [Common Mark Fields](common_en.md) for shared fields.

| Field | Type and Default | Description |
| --- | --- | --- |
| `kdeTransform` | `KdeTransform`, required | KDE configuration including the kernel function, input fields, bandwidth, grouping, output fields, and number of sampling steps |

## KdeRegressionTransform Fields

The commonly used `KdeRegressionTransform` implementation of `kdeTransform` provides the following fields:

| Field | Description |
| --- | --- |
| `fields` | Estimates a one-dimensional probability density when one field is provided, or performs kernel regression when two fields are provided |
| `method` | Kernel function, defaults to `KernelFuns.gaussian` |
| `bandwidth` | Kernel bandwidth; estimated automatically when omitted |
| `groupBy` | Grouping fields; KDE is calculated independently for each group |
| `asFields` | Output field names, defaults to `['x', 'y']` |
| `extent` | Sampling extent; uses the input value range when omitted |
| `steps` | Number of sampling points, defaults to `100` |

## Example: Probability Density Plot

```dart
import 'package:graviz/graviz.dart';

final option = ChartOption(
  marks: [
    DensityMark(
      encoders: [
        xField<Map<String, Object?>>('value'),
        yField<Map<String, Object?>>('density'),
      ],
      dataProvider: ConstDataProvider([
        {'value': 12.0},
        {'value': 13.5},
        {'value': 15.0},
        {'value': 15.5},
        {'value': 18.0},
      ]),
      kdeTransform: const KdeRegressionTransform(
        fields: ['value'],
        asFields: ['value', 'density'],
        steps: 32,
      ),
    ),
  ],
);
```
