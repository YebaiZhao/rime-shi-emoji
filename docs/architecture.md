# 架构与构建

## 运行时职责

| 文件 | 职责 |
|---|---|
| `processor.lua` | 对高亮且有匹配的完整中文候选，处理 ⌥+回车；可选 `0` 按静态配置输出、`⌥+0` 输出相反模式；不接管 Tab 或 Shift+0 |
| `filter.lua` | 默认透传原候选，只给当前高亮项追加统一的联想预览；可选候选槽模式下，在页末插入随高亮变化、只提交 Emoji 的候选 |
| `matcher.lua` | 用 trie 检索词组，用压平索引找保护词，逐条执行关系的匹配范围 |
| `word_boundary.lua` / `boundary_data.lua` | 新审定句中线索的分词边界和语境判定；简繁词频表从固定词典离线生成 |
| `compose.lua` | 最多三个不重叠、不同概念，按原文顺序组合；每个概念只选一个结果，固定组合不拆分 |
| `settings.lua` | 启动时读取并校验方案配置中的肤色、性别和重口联想值 |
| `variants.lua` | 性别/肤色偏好与明确性别表达保护 |
| `match_metadata.lua` | 构建时生成的保护词索引、分句和否定词；保护词以节点偏移和边两段字节串存储，发散档扩展复用同一份索引 |
| `tier_data.lua` | 已审定三档关系与句中权限，离线生成 |
| `entry_data.lua` | 已审定自然名的完整候选补充表；不进入子串 trie 或新增保护词 |
| `pinyin.lua` / `pinyin_data.lua` | 可选的完整全拼中文名称候选，仅显式接入且诗Emoji开启时工作；不写用户词库 |
| `variant_data.lua` | 固定 Unicode 目录中确实存在的变体，离线生成 |
| `adult.lua` | 仅在发散档且配置未关闭时加载的重口联想库；文件名保留以兼容既有数据 |

主开关关闭或英文模式直接透传；开启且发生查询后才建立索引，模块内复用。关闭不保证立刻回收索引内存。插件不运行 shell、网络请求、后台进程或模型，不采集输入日志；宿主能力及其日志策略另计。

默认安装不增加候选行，也不改变页面大小。可选的[数字候选槽](experimental-candidate-slot.md)会改变页面大小与 `7` 键用途；另有[0 键实验](experimental-zero-key.md)不增加候选行，仅在高亮词有联想时接管 `0`／`⌥+0`，并通过静态配置 `shi_emoji/emoji_only`切换两键各自的「原文＋Emoji／仅Emoji」行为。两种实验不同时启用。

新增的句中线索需要两端均处在词边界。否定、引用和转述保留其中的词线索，原有句中关系继续使用词组保护和四字否定窗口。词边界由词频估计，候选文字由宿主提供，生僻词和复杂语境仍会导致误判。详见 [词边界](word-boundaries.md)。

短词会按完整候选长度分层：人工明确映射和逐词审定的明确双字映射可独立触发；其余弱双字映射需至少 5 字上下文，少量宽泛单字只在长候选中可用。三字词没有这项长度限制，缺失的明确说法在人工联想库补齐。原始模型建议不因这项策略而删除；最终运行时由 `data/short_term_policy.json` 与合并规则决定。

繁体与简体共用语义规则。`data/traditional_aliases.json` 是用 OpenCC `s2t`、`s2tw`、`s2hk` 在构建时生成的字形别名；显式人工词条优先，自动别名相互冲突时生成器会报错。保护词、否定词和分句标记也同步转换，避免只扩词条导致繁体句中的误匹配。运行时只查已经生成的 Lua trie，不调用 OpenCC，也不改宿主候选的原字形。地区口语差异与一简多繁歧义仍需人工补充和回归。

## 不运行模型也能构建发布包

Python 3.10+。仓库包含已生成的数据和完整来源记录，以下命令使用标准库：

```sh
PYTHONPATH=src python3 -m shi_emoji.preferences
PYTHONPATH=src python3 -m shi_emoji.tier_export
PYTHONPATH=src python3 -m unittest discover -s tests -v
python3 scripts/package_runtime.py
```

输出 `dist/rime-shi-emoji-runtime.zip`，附文件摘要；相同构建环境、相同文件内容得到相同 ZIP。不同 Python/zlib 版本不承诺压缩字节完全一致。模型权重、个人 profile、完整原始预测和 Python 均不进入运行时 ZIP。

只有在词库、短词策略或保护词源发生变化时，才需重新生成繁体别名。开发环境安装 `pip install -e '.[traditional]'` 后，依次运行 `PYTHONPATH=src python3 -m shi_emoji.traditional` 与 `PYTHONPATH=src python3 -m shi_emoji.tier_export`。OpenCC 固定为 1.4.2，只用于构建；普通用户及从已提交产物重新打包的开发者不需要它。别名产物记录源数据指纹，词库变更却未重生成时导出会明确失败。

## 重新生成词法目录与保护词

首次获取固定数据需要网络，随后可用缓存离线生成：

```sh
PYTHONPATH=src python3 -m shi_emoji.sources
PYTHONPATH=src python3 -m shi_emoji.coverage --fetch --check
PYTHONPATH=src python3 -m shi_emoji.wordguards
PYTHONPATH=src python3 -m shi_emoji.traditional
PYTHONPATH=src python3 -m shi_emoji.boundaries
PYTHONPATH=src python3 -m shi_emoji.preferences
PYTHONPATH=src python3 -m shi_emoji.tier_export
```

`sources` 会刷新离线模型的查询/目录输入；若之后重用旧预测，哈希改变会阻止 `--reuse`，需要明确重跑推理。生成 Lua 不需要重新推理。数据哈希分别记录在 `source_manifest.json`、`lexical_phrases.json`、`word_guards.json` 和模型审核记录中。

## 测试分层

标准库测试可检查数据、导出、打包；Lua 测试需要系统 `liblua5.4` 或本机 Squirrel 库。CI 配置安装系统 Lua，原生 Rime 测试在 Linux 上仍会跳过。

本机原生检查需要 Squirrel、已编译中文字典及 PyYAML（可安装项目 `test` extra）。先新建一次性 profile：

```sh
python3 scripts/prepare_wanxiang_probe.py --source /path/to/compiled/rime --output dist/release-probe
python3 scripts/check_release.py --profile dist/release-probe
```

`--source` 只读引用静态资源；`--output` 必须新建，绝不能用活动用户目录。严格检查拒绝没有隔离标记的 profile，出现任何跳过测试即失败。直接 `unittest` 允许报告跳过项，不等于完整发布验证。

## 离线模型建库（可选）

`pip install -e '.[build]'` 提供建库工具；固定模型为 `sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2`，revision `e8f8c211226b894fcb81acc59f3b34ba3efd5f42`。需先将该版本权重准备到 Hugging Face 本地缓存，生成器使用 `local_files_only=True`；不替用户自动下载或安装模型。

历史模型的输入、原始预测、审核记录保留在源码仓库。其复现环境没有完整依赖锁，不承诺在所有环境重新推理会得到逐字节相同结果；运行时发布包可从提交的产物构建。参见 [历史模型审核记录](model-supervision.md)。不要为改写历史文档而修改已签核摘要，也不要把“记录了审核哈希”描述为数字签名。

早期独立拼音词典构建器和实验 schema 仍保留在源码中，不属于当前用户安装路径。
