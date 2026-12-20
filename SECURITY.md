# 安全策略 / Security Policy

> 中文 · English 见后半部分 / Chinese first, English below.

## 支持的版本 / Supported versions

| 版本 / Version | 是否支持 / Supported |
| ---- | ---- |
| `master`（开发分支）/ development branch | ✅ |
| v0.1.x 及之后的正式发布 / v0.1.x and later releases | ✅ |
| 更早版本 / older versions | ❌ 不单独修补 / no dedicated patches |

## 报告漏洞 / Reporting a vulnerability

**请不要公开开 Issue 报告安全漏洞。** 请使用 GitHub 的私密漏洞报告通道：

**Do not open a public issue.** Please use GitHub's private vulnerability reporting:

1. 打开 [Report a vulnerability](https://github.com/namophice/little-meme/security/advisories/new)（仓库 Security → Report a vulnerability）。
2. 若该入口未启用，请在 [Discussions](https://github.com/namophice/little-meme/discussions) 联系维护者要求开启私密通道后再提交。If the entry is not enabled yet, contact the maintainer via Discussions first.

报告请包含 / Please include:

- 应用版本与平台（Windows / Android）/ app version and platform
- 复现步骤与最小用例 / reproduction steps and a minimal case
- 影响评估（能造成什么后果）/ impact assessment
- 是否已有 PoC（如有）/ whether you have a proof of concept

## 响应期望 / What to expect

- **5 个工作日内**确认收到并给出初步评估 / acknowledgement within 5 business days
- 修复目标 **30 天内**，重大漏洞协商提前披露 / fix targeted within 30 days; critical issues coordinated for prompt disclosure
- 修复发布后在 Security Advisory 中致谢（除非你要求匿名）/ credit in the advisory unless you prefer anonymity

## 范围 / Scope

**在范围内 / In scope**：应用本体——图片导入与解析、文件读取与存储、快捷面板、剪贴板、系统分享等本地攻击面。The app itself: image import/parsing, file handling, quick panel, clipboard, system share.

**不在范围内 / Out of scope**：钓鱼与社交工程；仅存在于第三方依赖上游的已知漏洞（请转报上游）；对非最新支持版本的报告。Phishing and social engineering; issues only in upstream dependencies (report upstream); reports against unsupported versions.
