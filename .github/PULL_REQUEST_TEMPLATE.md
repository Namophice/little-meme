<!-- 感谢贡献！请填写本模板；不完整的 PR 可能被要求补充。 / Thanks! Please fill in this template; incomplete PRs may be asked for more details. -->

## 变更类型 / Type of change

- [ ] 🐛 Bug 修复 / Bug fix
- [ ] ✨ 新功能 / New feature
- [ ] 🔧 重构（不改行为）/ Refactor (no behaviour change)
- [ ] 📝 文档 / Documentation
- [ ] 🧹 杂项（构建、CI、依赖）/ Chore (build, CI, dependencies)

## 关联 Issue / Related issue

<!-- 必填：Closes #123 / Required: Closes #123 -->

Closes #

## 变更内容 / What changed

<!-- 做了什么、为什么这么做（中英任一即可，中文优先）/ What and why -->

-

## 验证方式 / How was it tested

<!-- 跑过哪些命令、做过哪些手工目检 / Which commands ran, what manual checks were done -->

-

## 自查清单 / Checklist

- [ ] `flutter analyze` 干净；`flutter test` 全绿（本地或 CI）/ `flutter analyze` is clean and `flutter test` passes
- [ ] 新功能或行为变更附带测试，未回退既有测试 / New or changed behaviour has tests; existing tests still pass
- [ ] 中英 ARB 成对，已运行 `flutter gen-l10n`（如涉及文案）/ Chinese & English ARB strings updated in pairs, `flutter gen-l10n` run (if text changed)
- [ ] 文档已同步：`docs/design/` 相关文档、`CHANGELOG.md`、根 `README.md` 状态（如涉及行为）/ Docs updated: `docs/design/`, `CHANGELOG.md`, root `README.md` (if behaviour changed)
- [ ] 无调试残留（临时文件、`tmp_*` 测试、废弃注释）/ No debug leftovers (temp files, `tmp_*` tests, stale comments)
- [ ] 新增依赖已在 PR 说明中给出理由并锁定精确版本 / New dependencies are justified in the description and pinned to exact versions
- [ ] 涉及 UI 的改动已做浅 / 深 × 桌面 / 移动目检 / UI changes were visually checked (light/dark × desktop/mobile)
