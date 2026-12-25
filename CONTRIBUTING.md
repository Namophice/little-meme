# 贡献指南 / Contributing to Little Meme

> 中文 · English 见后半部分 / A bilingual guide: Chinese first, English below.

感谢你对 Little Meme 的兴趣！项目目前处于 **v0.1.1-beta.2 发布收尾阶段，贡献入口暂未正式开放**；本文件先定义贡献流程，正式开放后所有贡献按此执行。在此之前，欢迎通过 [Issue](https://github.com/namophice/little-meme/issues) 提需求与建议。

Thanks for your interest in Little Meme! The project is in **v0.1.1-beta.2 release wrap-up; the contribution window is not officially open yet**. This document defines the process that all contributions will follow once it opens. Until then, feel free to open an [issue](https://github.com/namophice/little-meme/issues) with ideas.

请互相尊重，就事论事；维护者保留关闭不当内容的权利。

Please be respectful and stay on topic; maintainers reserve the right to close inappropriate content.

---

## 1. 开发环境 / Development environment

需要 Flutter stable 与对应平台工具链（Windows / Android）。Requires Flutter stable and the platform toolchains.

```bash
flutter pub get

# 修改数据库表或 ARB 文案后重新生成代码 / regenerate after changing DB tables or ARB strings
flutter gen-l10n
dart run build_runner build

flutter analyze   # 必须干净 / must be clean
flutter test      # 必须全绿 / must pass
```

构建命令与数据存储位置见根 [README](./README.md)。Build commands and data locations are documented in the root README.

## 2. 分支与提交规范 / Branch & commit conventions

- `master` 是集成分支，直接推送仅限维护者；贡献一律从 `master` 拉分支。`master` is the integration branch; contributions branch off it.
- 分支命名 / branch naming：`feat/<简述>`、`fix/<简述>`、`docs/<简述>`、`chore/<简述>`。
- 提交信息遵循 [Conventional Commits](https://www.conventionalcommits.org/)，subject 用英文，如 `fix(import): skip zero-byte files during scan`。Commit messages follow Conventional Commits with an English subject.
- 一个提交只做一件事；避免格式化与逻辑变更混在同一提交。Keep each commit focused; don't mix reformatting with logic changes.

## 3. Issue 规范 / Issue guidelines

- Bug 用 🐛 Bug 报告表单，功能请求用 ✨ 功能请求表单，字段请填全。Use the provided issue forms and fill in every required field.
- 「怎么用」类问题走 [Discussions](https://github.com/namophice/little-meme/discussions)，不要开 issue。Usage questions go to Discussions, not issues.
- 安全漏洞**不要**公开开 issue，见 [SECURITY.md](./SECURITY.md)。Never open a public issue for security vulnerabilities — see SECURITY.md.

## 4. Pull Request 流程 / Pull Request workflow

1. **先开 issue 讨论**：行为变更类改动先有 issue 达成共识，再动手。Discuss behaviour-changing work in an issue first.
2. **小步提交**：一个 PR 只解决一个问题，便于评审与回滚。One problem per PR.
3. **PR 模板必填**：关联 issue（`Closes #xx`）、变更内容、验证方式、自查清单逐项勾选。Fill in the PR template completely.
4. **CI 必须通过**：`flutter analyze` 干净 + `flutter test` 全绿是合并前提。CI must pass before merge.
5. **评审**：维护者评审后合并；评审意见以新提交跟进，不重写历史（除非维护者要求）。Maintainers review before merge; address feedback with new commits.

## 5. 质量要求 / Quality bar

- 新功能与 bug 修复必须附带测试；不得回退既有测试。New features and fixes need tests; never regress existing tests.
- `flutter analyze` 保持零告警。Keep `flutter analyze` warning-free.
- 不留调试残留：临时文件、`tmp_*` 测试、废弃注释一律不进 PR。No debug leftovers.
- UI 改动需做浅 / 深 × 桌面 / 移动目检并在 PR 中说明。Visually check UI changes (light/dark × desktop/mobile) and say so in the PR.

## 6. 文档同步义务 / Documentation sync duty

改了行为就改文档，二者在同一 PR 内完成：

Behaviour changes and doc updates ship in the same PR:

- 需求与设计：`docs/design/` 对应文档（新增专题则新建文件并登记到 `docs/design/README.md` 索引）；
- 用户可见变更记入 `CHANGELOG.md`；
- 状态类变化同步根 `README.md`（开发进度、特性列表）。

## 7. 国际化 / Internationalization

- 界面文案中英成对修改，改完运行 `flutter gen-l10n` 并提交重新生成的文件。Keep Chinese and English ARB strings in pairs and commit regenerated files.
- 不允许只改一侧文案。Never update only one language.

## 8. 新增依赖 / New dependencies

- 新依赖须在 PR 说明中写明理由与替代方案，并**锁定精确版本**（本仓库惯例，不写 `^` 范围）。Justify every new dependency in the PR and pin the exact version.
- 优先复用已有依赖与 `lib/platform/` 抽象。Prefer existing dependencies and the `lib/platform/` abstraction.

## 9. 许可证 / License

本项目采用 [GNU GPL-3.0](./LICENSE) 发布。提交贡献即表示你同意以 GPL-3.0 授权你的贡献。

This project is licensed under the GNU GPL-3.0. By contributing, you agree to license your contribution under GPL-3.0.
