import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:dart_style/dart_style.dart';

final _formatter = DartFormatter(languageVersion: DartFormatter.latestLanguageVersion, pageWidth: 100);

String formatExampleSource(String source, {String? title}) {
  final visitor = _ExampleSourceVisitor();
  parseString(content: source, throwIfDiagnostics: false).unit.accept(visitor);
  final selected = visitor.examples.where((call) {
    final first = call.$2.arguments.firstOrNull?.argumentExpression;
    return first is StringLiteral && first.stringValue == title;
  }).firstOrNull;
  final example = selected ?? (visitor.examples.length == 1 ? visitor.examples.single : null);
  if (example == null) return source;
  final option = example.$2.arguments
      .whereType<NamedArgument>()
      .where((arg) => arg.name.lexeme == 'option')
      .firstOrNull
      ?.argumentExpression;
  if (option == null) return source;
  if (_callName(option) == 'ChartOption') {
    final enclosing = visitor.functions.values
        .where((function) => function.$2.offset < example.$1.offset && function.$2.end > example.$1.end)
        .firstOrNull;
    if (enclosing != null && enclosing.$2 is BlockFunctionBody) {
      final body = enclosing.$2 as BlockFunctionBody;
      if (body.block.statements.length > 1) {
        // 保留构造图表所依赖的局部变量
        final block = source
            .substring(body.offset, body.end)
            .replaceRange(example.$1.offset - body.offset, example.$1.end - body.offset, option.toSource());
        return _formatter.format('ChartOption ${enclosing.$1} $block');
      }
    }
    return _formatExpression(option);
  }
  final function = visitor.functions[_callName(option)];
  if (function == null) return source;
  final body = function.$2;
  final expression = switch (body) {
    ExpressionFunctionBody() => body.expression,
    BlockFunctionBody() when body.block.statements.length == 1 && body.block.statements.single is ReturnStatement =>
      (body.block.statements.single as ReturnStatement).expression,
    _ => null,
  };
  if (expression != null && _callName(expression) == 'ChartOption') return _formatExpression(expression);
  return _formatter.format('ChartOption ${function.$1} ${source.substring(body.offset, body.end)}');
}

String _formatExpression(Expression expression) {
  final statement = _formatter.formatStatement('${expression.toSource()};').trimRight();
  return statement.substring(0, statement.length - 1);
}

String? _callName(Expression expression) => switch (expression) {
  MethodInvocation() => expression.target?.toSource() == 'ExampleItem' ? 'ExampleItem' : expression.methodName.name,
  InstanceCreationExpression() => expression.constructorName.type.toSource(),
  _ => null,
};

class _ExampleSourceVisitor extends RecursiveAstVisitor<void> {
  final examples = <(Expression, ArgumentList)>[];
  final functions = <String, (String, FunctionBody)>{};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (_callName(node) == 'ExampleItem') examples.add((node, node.argumentList));
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (_callName(node) == 'ExampleItem') examples.add((node, node.argumentList));
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    functions[node.name.lexeme] = ('${node.name.lexeme}${node.parameters?.toSource() ?? '()'}', node.body);
    super.visitMethodDeclaration(node);
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    final function = node.functionExpression;
    functions[node.name.lexeme] = ('${node.name.lexeme}${function.parameters?.toSource() ?? '()'}', function.body);
    super.visitFunctionDeclaration(node);
  }
}
