---
name: mgg-to-mp3
description: Convert QQ Music .mgg files, including current macOS files with a musicex footer, into verified MP3 audio while preserving the encrypted sources. Use when Codex needs to inspect MGG/QMC encryption variants, recover audio with the local QQ Music Mac key store, batch-transcode decrypted OGG to MP3, or diagnose converters that report success but produce corrupt audio.
---

# MGG 转 MP3

把 QQ 音乐 Mac 客户端下载的 `.mgg` 恢复为 OGG，再编码为经过完整校验的 MP3。默认保留源文件，优先使用已经支持 `musicex` 和 macOS MMKV 密钥库的成熟工具。

## 必须遵守

- 只处理用户有权访问并明确指定的文件。
- 不修改、删除或覆盖源 `.mgg`。
- 不记录、展示或提交 QQ 音乐密钥、账户标识、歌曲文件及中间音频。
- 不使用 `um --remove-source`，也不要用 `-V` 输出密钥调试日志。
- 不把“生成了 `.ogg` 文件”视为成功；必须通过 `ffprobe` 和整首解码检查。
- 输出已存在时默认停止；仅在用户明确要求覆盖时传 `--overwrite`。

## 技术路线

1. 检查输入、数量、体积和文件尾部。尾部出现 `musicex\0` 时，直接采用新版密钥库路线。
2. 在 macOS 上确认 QQ 音乐本地数据仍存在：
   - `~/Library/Preferences/com.tencent.QQMusicMac.plist`
   - `~/Library/Containers/com.tencent.QQMusicMac/Data/Library/Application Support/QQMusicMac/iData`
3. 使用 `scripts/install_um.sh` 安装锁定版本的 `um-cli`，或使用用户已有且可信的 `um`。
4. 先以单个 `.mgg` 运行 `scripts/mgg_to_mp3.sh`。只有 MP3 整首解码通过后才批量处理目录。
5. 使用 `scripts/verify_mp3.sh` 对交付目录做独立复验，并核对源文件数与 MP3 数量。

详细原理、路线选择和已知失败方式见 [references/technical-methods.md](references/technical-methods.md)。只有在需要解释技术、排查密钥或判断旧工具是否适用时读取该文件。

## 快速执行

在可写的临时目录安装解密器：

```bash
bash scripts/install_um.sh /absolute/path/to/tools
```

先验证一首：

```bash
bash scripts/mgg_to_mp3.sh \
  --input "/absolute/path/to/song.mgg" \
  --output "/absolute/path/to/output" \
  --um "/absolute/path/to/tools/um"
```

单首成功后批量转换同一目录下的 `.mgg`：

```bash
bash scripts/mgg_to_mp3.sh \
  --input "/absolute/path/to/mgg-folder" \
  --output "/absolute/path/to/output" \
  --um "/absolute/path/to/tools/um" \
  --bitrate 320k
```

独立验证，`15` 替换为源文件数量：

```bash
bash scripts/verify_mp3.sh "/absolute/path/to/output" 15
```

## 完成标准

- 每个源 `.mgg` 都有同名 `.mp3`。
- 每个输出的音频编码为 MP3，且能从头到尾无错误解码。
- 单首输入和输出时长基本一致；允许编码器产生极小的封装时长差。
- 输出数量等于源文件数量。
- 源 `.mgg` 的数量、大小和修改时间未发生变化。
- 汇报输出目录、数量、编码参数、总时长和验证结果。

## 快速止损

- `ffmpeg` 直接读取 `.mgg` 失败是正常现象；不要反复尝试换后缀。
- 旧版静态 QMC 掩码解码器可能返回“成功”但产生无有效 `OggS` 头的坏文件；一次 `ffprobe` 失败即停止该路线。
- 不要优先注入 QQMusic 进程。macOS Hardened Runtime 常会阻止附加，且本 Skill 已有无需注入的本地密钥库方案。
- `um` 报 `no key found for musicex tag` 时，先确认输入仍位于 QQ 音乐记录的原始绝对路径，并确认本地 plist 与 iData 存在；不要猜密钥。
