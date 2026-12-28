# Release v{VERSION} ({DATE})

> 模板使用说明：复制本文件到 Release 草稿中，替换 `{占位符}`，删除不适用的章节。
> 版本号遵循 [语义化版本](https://semver.org/lang/zh-CN/)：`主版本.次版本.修订号`（如 v1.4.2）。
> 如有前置版本，可用 GitHub 的 "Generate release notes" 自动生成变更列表，再补充下方的人工章节。

## 📝 摘要

一句话说明本次发布的核心变化，让不看细节的人也能快速了解。

## ✨ 新增功能

- #PR/Issue 标题 —— 简要说明（@贡献者）
- #PR/Issue 标题 —— 简要说明（@贡献者）

## 🔄 变更与改进

- #PR/Issue 标题 —— 简要说明
- 性能优化：具体描述（提升/降低了什么，幅度多少）

## 🐛 问题修复

- #PR/Issue 标题 —— 修复了什么场景下的什么问题
- #PR/Issue 标题 —— 修复了什么场景下的什么问题

## ⚠️ 破坏性变更（Breaking Changes）

> 没有则删除本章节。

- **改动点**：原来的行为 → 现在的行为
- **迁移方法**：用户需要做什么才能适配，用行内代码说明旧 / 新写法，如 `旧写法` → `新写法`

## 📦 安装 / 升级

> 本项目为 Flutter 应用，无命令行包管理器安装方式，按平台分发安装包：

- 桌面端：从发布页下载对应平台安装包（Windows `.exe` / `.zip`），解压 / 运行即可。
- Android：安装发布页的 `app-release.apk`，或从商店侧载。
- 从源码构建：见 `README.md`。

## 📋 完整变更日志

对比上一版本的完整提交记录：
`https://github.com/{OWNER}/{REPO}/compare/{PREV_TAG}...v{VERSION}`

## 🔗 相关链接

- 文档：https://github.com/{OWNER}/{REPO}/blob/{TAG}/docs/
- 问题反馈：https://github.com/{OWNER}/{REPO}/issues/new
- 已知问题：#{KNOWN_ISSUE_NO}

## 👏 贡献者

感谢本次发布的贡献者：@user1 @user2 @user3

---

**完整版本历史**：https://github.com/{OWNER}/{REPO}/releases
