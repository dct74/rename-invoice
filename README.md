# 发票重命名工具 (Rename Invoice)

一款 macOS 命令行工具，自动识别电子发票文件中的发票号码，并将文件重命名为 `{发票号码}-电子发票.{扩展名}` 格式，方便整理和归档。

## 功能特性

- **智能识别发票号码**：支持中文关键字匹配（发票号码 / 发票号 / 票号 / No），自动提取 8~20 位发票号码
- **多格式支持**：支持 PDF、JPG、JPEG、PNG 格式的发票文件
- **双引擎提取**：PDF 文件优先直接提取文本，失败后自动降级为 OCR 识别；图片文件使用 Vision 框架 OCR 识别
- **批量处理**：支持传入文件夹路径，自动扫描所有支持的发票文件
- **并发处理**：多文件并发处理，带实时进度动画
- **安全重命名**：目标文件名已存在时跳过，避免覆盖
- **中文 OCR 优化**：识别语言优先设置为中文简体 + 英文

## 环境要求

- Apple Silicon macOS 10.15 (Catalina) 或更高版本
- Xcode Command Line Tools（用于编译）
- 无需第三方依赖，全部使用系统原生框架（Vision、PDFKit、CoreGraphics）

## 安装步骤

```bash
# Homebrew 安装
brew install --formula dct74/tap/rename-invoice
```

## 使用方法

### 重命名单个文件

```bash
rename-invoice ~/Downloads/发票.pdf
```

### 批量处理文件夹中所有发票

```bash
rename-invoice ~/Downloads/
```

### 同时处理多个路径

```bash
rename-invoice ~/Downloads/invoice1.pdf ~/Downloads/invoice2.jpg ./发票文件夹
```

### 处理带空格的路径

```bash
rename-invoice "/Users/me/My Invoices/发票文件.pdf"
```

### 处理示例

处理前：
```
Downloads/
├── 乱七八糟的名字1.pdf   →   3100239876-电子发票.pdf
├── 发票扫描件.jpg         →   4400192837-电子发票.jpg
└── 报销凭证.png           →   5100394857-电子发票.png
```

## 工作原理

1. **解析路径**：支持命令行传入的文件路径或文件夹路径
2. **提取文本**：
   - PDF 文件：先尝试直接提取文本层，失败则渲染成图片后进行 OCR
   - 图片文件：直接使用 Vision 框架进行 OCR 识别
3. **匹配发票号**：在识别结果中查找 `发票号码` / `发票号` / `票号` / `No` 等关键字，提取其后的数字作为发票号码
4. **重命名文件**：将原始文件重命名为 `{发票号码}-电子发票.{原始扩展名}`

## 输出示例

```bash
$ rename-invoice ~/Downloads/my_invoice.pdf
Proceeding... ⠋
Done! Success: 1 | Failed: 0
```

处理成功/失败数量会以绿色/红色区分显示。

## 文件说明

| 文件 | 说明 |
|---|---|
| `rename_invoice.swift` | 单文件版本（含未定义变量 bug，供参考） |
| `rename-invoice-cli/main.swift` | SPM 包版本，修复了并发线程安全问题 |
| `rename-invoice-cli/Package.swift` | Swift 包配置文件，最低支持 macOS 10.15 |

## 许可证

MIT
