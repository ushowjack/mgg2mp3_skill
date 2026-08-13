# mgg2mp3 Skill

一个面向 Codex 的本地音频转换 Skill，用于在 macOS 上把 QQ 音乐下载的 `.mgg` 文件（包括 `musicex` 加密格式）转换为经过完整校验的 MP3。

它不会修改或删除原文件。转换在本机完成，不上传歌曲、密钥或 QQ 音乐数据。

## 已验证

- 实测转换 15 首 `musicex` 歌曲，成功 15/15
- 输出 MP3：320 kbps
- 总时长：3741.614 秒
- 整批转换耗时约 92 秒（实际速度取决于电脑和歌曲数量）
- 每个文件均经过格式识别和完整解码校验
- 转换前后源文件校验值一致

## 适用范围

- macOS
- QQ 音乐 Mac 版下载的 `.mgg` 文件
- 原电脑上仍保留 QQ 音乐的本地密钥数据
- 单个文件或同一目录下的一批文件

QQ 音乐常见数据位置：

```text
~/Library/Preferences/com.tencent.QQMusicMac.plist
~/Library/Containers/com.tencent.QQMusicMac/Data/Library/Application Support/QQMusicMac/iData
```

如果歌曲已被移动到另一台电脑，而原电脑的密钥数据不存在，`musicex` 文件通常无法解密。

## 安装为 Codex Skill

```bash
git clone https://github.com/ushowjack/mgg2mp3_skill.git
mkdir -p ~/.codex/skills
cp -R mgg2mp3_skill/mgg-to-mp3 ~/.codex/skills/
```

重新开启一个 Codex 任务后，可以直接说：

```text
使用 $mgg-to-mp3，把这个目录里的 mgg 转成 mp3
```

Skill 的完整说明见 [`mgg-to-mp3/SKILL.md`](mgg-to-mp3/SKILL.md)。

## 直接使用脚本

### 1. 安装依赖

先确保已安装 FFmpeg：

```bash
brew install ffmpeg
```

再下载并校验固定版本的 `um` 解密工具：

```bash
cd mgg2mp3_skill/mgg-to-mp3
TOOL_DIR="$HOME/Library/Application Support/mgg-to-mp3"
bash scripts/install_um.sh "$TOOL_DIR"
```

安装脚本固定使用 `um-cli v0.2.19`，并校验官方发布包的 SHA-256。支持 Apple 芯片和 Intel Mac。

### 2. 转换单首歌曲

```bash
bash scripts/mgg_to_mp3.sh \
  --input "/绝对路径/歌曲.mgg" \
  --output "/绝对路径/输出目录" \
  --um "$TOOL_DIR/um"
```

### 3. 批量转换一个目录

```bash
bash scripts/mgg_to_mp3.sh \
  --input "/绝对路径/mgg目录" \
  --output "/绝对路径/mp3目录" \
  --um "$TOOL_DIR/um"
```

目录模式只处理当前目录中的 `.mgg` 文件，不递归进入子目录。已有同名输出时默认停止，明确需要覆盖时再加 `--overwrite`。

### 4. 独立验证结果

```bash
bash scripts/verify_mp3.sh "/绝对路径/mp3目录"
```

验证脚本会检查文件数量、音频编码，并对每个 MP3 执行完整解码测试，避免把“文件已生成”误判成“转换成功”。

## 工作方式

```text
.mgg / musicex
      ↓ 本地解密
临时 OGG
      ↓ FFmpeg 转码
320 kbps MP3
      ↓ ffprobe + 完整解码
已验证的输出文件
```

临时 OGG 会在任务结束后清理；源 `.mgg` 文件始终保留。文件名形如 `歌手 - 歌名.mgg` 时，脚本还会写入基础 MP3 标签。

更完整的格式判断、工具选择与失败原因见 [`technical-methods.md`](mgg-to-mp3/references/technical-methods.md)。

## 常见问题

### 提示找不到 `musicex` 密钥

优先确认文件是否仍在原 QQ 音乐环境中，并检查上面的 plist 与 `iData` 是否存在。不要公开或上传这些文件。

### 已生成文件，但播放器无法播放

运行 `scripts/verify_mp3.sh`。部分旧脚本只检查扩展名或文件头，可能留下损坏的 OGG/MP3；本项目要求完整解码通过才算成功。

### 输出文件已经存在

脚本默认不覆盖，避免误删婚礼歌单等重要结果。确认目标目录无误后使用 `--overwrite`。

## 安全说明

- 全程本地处理
- 不提交歌曲、密钥、QQ 音乐数据或转换产物
- 不建议开启解密工具的详细调试输出，以免终端中出现敏感信息
- 安装脚本仅从 [`um-cli`](https://git.um-react.app/um/cli) 的固定版本发布页下载工具

底层转码使用 [FFmpeg](https://ffmpeg.org/)。
