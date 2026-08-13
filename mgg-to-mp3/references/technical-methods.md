# 技术方式与路线选择

## 目录

- [推荐路线](#推荐路线)
- [文件和密钥结构](#文件和密钥结构)
- [为何必须做完整校验](#为何必须做完整校验)
- [失败路线与适用边界](#失败路线与适用边界)
- [依赖与来源](#依赖与来源)

## 推荐路线

### 1. 从 QQ 音乐 Mac 本地密钥库恢复 OGG

使用 `um-cli v0.2.19`。它能读取 QQ 音乐 Mac 10.x/11.x 沙箱目录中的 MMKV 数据，把 `.mgg` 的绝对路径或 `musicex` 中记录的媒体文件名映射到 ekey，再派生流密码并恢复原始 OGG。

关键点：

- 新版 `musicex` 尾部本身不包含可直接使用的媒体密钥。
- 本地密钥映射通常位于 `iData` 下的 MMKV 文件中。
- QQ 音乐 plist 提供定位并解密相应 MMKV 所需的账户设备标识。
- 源文件最好保留在 QQ 音乐下载时的原始绝对路径；密钥表可能以完整路径为键。
- 不开启 `um -V`，因为 verbose 日志会打印密钥映射。

### 2. 使用 FFmpeg 转为 MP3

MGG 恢复出的音频通常是 OGG/Vorbis。使用 `libmp3lame` 编码为 MP3：

- 默认比特率：320 kbps CBR。
- 保持源采样率和声道数。
- 从 `歌手-歌名.mgg` 的第一个连字符拆分基础 ID3 标签。
- 在临时目录完成编码和验证后，再移动到交付目录，避免留下半成品。

### 3. 两阶段验证

对恢复的 OGG 和最终 MP3 都执行：

1. `ffprobe` 检查是否存在预期音频流。
2. `ffmpeg -f null -` 从头到尾解码，捕获中途损坏。
3. 批量完成后再次独立验证交付目录，并核对数量。

## 文件和密钥结构

`musicex` v1 的末尾 16 字节包含：

- 4 字节小端 TagSize，常见值为 `0xC0`。
- 4 字节小端 TagVersion，常见值为 `0x01`。
- 8 字节魔数 `musicex\0`。

标签还可包含 SongID、MediaID 和 MediaFileName。正确的处理方式是根据 MediaFileName 或源绝对路径去本地 QQ 音乐密钥库查 ekey，而不是把整个标签误当成旧版内嵌密钥。

`um-cli` 对 QMC 密钥的选择逻辑是：长派生密钥使用 RC4 路线，较短密钥使用 map cipher，缺少密钥的旧格式才可能使用静态 cipher。

## 为何必须做完整校验

旧版 Unlock Music 网页算法遇到新版 `musicex` 时可能回退到静态/旧版 QMC 掩码，仍然返回一个命名为 `.ogg` 的 Blob。这个文件可能：

- 没有有效 `OggS` 文件头。
- 被 `file` 识别为普通 `data`。
- 被 `ffprobe` 报为 `Invalid data found when processing input`。

因此“脚本退出码为 0”与“文件后缀是 `.ogg`”都不是成功标准。

## 失败路线与适用边界

### 直接 FFmpeg 或修改后缀

FFmpeg 不具备 QQ 音乐密钥，无法直接读取加密 `.mgg`。改后缀不会改变文件内容。

### 旧版静态 QMC 解码器

仅适合旧格式。对 `musicex` 文件必须经过音频头和整首解码验证；一次失败立即停止，不要批量产生坏文件。

### 注入 QQMusic 进程调用内部 Objective-C 方法

QQ 音乐 Mac 二进制包含 `QMStreamEncrypt`、`readEKeyFromFile:` 和 `convertEncFile:toDecFile:Ekey:` 等接口，但 Hardened Runtime 通常阻止普通用户附加进程。修改签名、关闭 SIP 或重新签名风险更高，也没有必要，故不作为默认路线。

### 在线寻找 MP3 替代下载

难以保证同版本、同音源、完整曲目和合法来源。已有本地源和密钥时，批量恢复更快且结果可核验。

## 依赖与来源

- 解密器源码：<https://git.um-react.app/um/cli>
- 锁定版本：<https://git.um-react.app/um/cli/releases/tag/v0.2.19>
- `musicex` 解析：`algo/qmc/qmc_footer_musicex.go`
- Mac 10.x+ 密钥加载：`algo/qmc/qmmac/v10_darwin.go`
- QMC 密钥和 cipher 选择：`algo/qmc/qmc.go`
- 音频转码和验证：<https://ffmpeg.org/>

`scripts/install_um.sh` 固定了 v0.2.19 的两个 macOS 架构包及其发布 SHA-256。升级版本时必须从发布页重新核对文件名、哈希、Mac 密钥读取逻辑和 `musicex` 支持，再修改脚本并做真实样本回归。
