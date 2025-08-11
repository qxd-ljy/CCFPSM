# 更新日志

本文档记录了 CCFPSM (Claude Code Full-Platform Supplier Management) 项目的所有重要变更。

格式基于 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.0.0/)，
并且本项目遵循 [语义化版本](https://semver.org/lang/zh-CN/)。

## [未发布]

### 计划中
- 添加配置文件加密功能
- 添加使用统计功能
- 支持配置文件导入导出
- 添加多语言支持

## [1.0.0] - 2025-08-11

### 新增
- 🌐 **Web 管理界面**: 基于 Vue 3 + Element Plus 的现代化 Web 界面
- 🖥️ **跨平台支持**: 完整支持 Linux、macOS 和 Windows 系统
- 📱 **响应式设计**: Web 界面支持桌面和移动设备
- 🛡️ **安全性增强**: 改进配置文件存储和环境变量管理
- 🎨 **现代化 UI**: 采用 Material Design 风格的用户界面
- 📊 **实时状态**: 显示当前激活的供应商状态
- 🔧 **批量操作**: 支持批量管理供应商配置
- 🏥 **健康状态检查**: 新增供应商连接状态监测
  - 支持单个供应商健康检查 (`health <name>`)
  - 支持所有供应商批量检查 (`health-all`)
  - 实时响应时间测量
  - 智能结果缓存机制
  - 详细的连接错误诊断
  - **Web界面集成**: 完整的可视化健康检查
    - 单个/批量健康检查按钮
    - 健康状态标签和响应时间显示
    - 专用的检查结果对话框
    - 汇总统计和详细结果展示
- 🔄 **双Token支持**: 同时支持 AUTH_TOKEN 和 API_KEY 两种认证方式
- 🚀 **简化同步机制**: 新终端自动加载，现有终端手动刷新
- 🔧 **环境变量管理**: 自动处理 ANTHROPIC_AUTH_TOKEN、ANTHROPIC_API_KEY、ANTHROPIC_BASE_URL
- 📝 **完整CLI支持**: 供应商添加、删除、更新、切换、列表、健康检查等功能
- 🎯 **智能Token识别**: 自动识别 sk-ant-api03- 格式的官方API密钥

### 技术栈
- **前端**: Vue 3 + Element Plus + Vite
- **后端**: FastAPI + Python 3.11 + Uvicorn
- **脚本**: Bash Shell (跨平台兼容)
- **存储**: JSON配置文件

### 核心特性
- 支持多个供应商配置管理
- 一键切换供应商
- 持久化配置存储
- Shell 环境集成
- 完整的Web和CLI双界面支持

---

## 版本说明

### 版本号格式

我们使用 [语义化版本](https://semver.org/lang/zh-CN/) 格式：`MAJOR.MINOR.PATCH`

- **MAJOR**: 不兼容的 API 更改
- **MINOR**: 向后兼容的功能性新增
- **PATCH**: 向后兼容的问题修正

### 变更类型

- 🎉 **新增**: 新功能
- 🔧 **改进**: 对现有功能的改进
- 🐛 **修复**: Bug 修复
- 🔄 **变更**: 对现有功能的修改
- 🗑️ **移除**: 移除的功能
- 🔒 **安全**: 安全相关的修复

---

## 贡献指南

如果您想为项目贡献代码或报告问题，请查看我们的 [贡献指南](CONTRIBUTING.md)。

## 获取帮助

如果您在使用过程中遇到问题，可以：

- 📝 [提交 Issue](https://github.com/qxd-ljy/CCFPSM/issues)
- 💬 [参与讨论](https://github.com/qxd-ljy/CCFPSM/discussions)
- 📧 联系作者：qxd-ljy

---

感谢所有为项目做出贡献的开发者！🚀
