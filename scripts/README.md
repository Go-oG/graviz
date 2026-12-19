# 模块发布

在项目根目录执行，只需指定一个版本号：

```sh
dart run scripts/publish.dart 0.0.2
```

首次使用前先执行 `flutter pub get`，并确保 `flutter` 在 PATH 中且已具备 pub.dev 发布权限。

脚本会自动发现 `packages/` 下直接包含 `pubspec.yaml` 的模块，将版本号统一为指定值，将模块间的 `dependencies` 和 `dev_dependencies` 更新为 `^版本号`，再按依赖顺序逐个运行 `flutter pub publish --force`。正式发布会保留更新后的版本号和依赖约束。

当前项目使用 Pub workspace，将内部的 `path` 依赖改为版本约束后，本地开发仍会使用工作区中的模块。`publish_to: none` 的模块会同步版本号和内部依赖，但不会上传；可发布模块依赖此类模块或出现循环依赖时，脚本会在写入文件前报错。

发布前可以先检查：

```sh
dart run scripts/publish.dart 0.0.2 --dry-run
```

`--dry-run` 会临时更新各模块的 `pubspec.yaml`，逐个执行 `flutter pub publish --dry-run`，在检查成功、检查失败或命令启动失败后还原原始内容，不会上传代码。Pub 检查仍可能访问网络并更新本地依赖缓存。

正式发布前，脚本会逐个查询 pub.dev。若模块的目标版本已存在，脚本会跳过该模块并继续发布其余模块。查询失败时仍会尝试发布。若发布命令失败，脚本会再次查询，确认目标版本已存在后也会继续。正式发布结束时会列出本次未上传的模块及原因。

其他发布失败或检查失败仍会立即停止并返回失败退出码。已上传的模块不会回滚，本地 `pubspec.yaml` 保留正式发布时的更新。如果新版本暂时无法被后续模块解析，等版本可用后，用同一版本号重新运行脚本即可。
