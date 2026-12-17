简体中文 | [English](#english)

# XHSLiquid（小红书液态玻璃版本绕过插件）

GitHub：**https://github.com/zhosix/XHSLiquid** · Copyright © 2026 zhosix

交流群：

- **QQ 群：1045595997**（[加群链接](https://qun.qq.com/universal-share/share?ac=1&authKey=68WjRxihKNF6h0Tiy3YRf38laumuG2iWqSZrljs%2FDKwlbXh3VdjMIr8sh6Q265Cx&busi_data=eyJncm91cENvZGUiOiIxMDQ1NTk1OTk3IiwidG9rZW4iOiIzR09ZT2t5OUNha2NUN1J3OUNTalBxaUJ2ZU13NW9QakNidDJRRWdRZnp5VmxidzBuWGNxRUpIUFN6QUR2MVVtIiwidWluIjoiOTE3NjM5OTUwIn0%3D&data=OaVYdY30H8XnRS8e4AAQ-WCIXe6GHpc23EtL1risW5EbjS003_o-Qvx90Ldgqm9eRgi1DVQ247bltYfuoLXR1A&svctype=4&tempid=h5_group_info)）
- **Telegram：[@sidekitezhosix](https://t.me/sidekitezhosix)**

独立 dylib：绕过小红书 iOS 27.1 版本检查中与液态玻璃底栏相关的 8 个安全点，内置**双指长按 2 秒呼出的配置面板**（可直接开关玻璃底栏）。既可配合「液态玻璃助手」使用，也可以不装助手直接在面板里开关。

## 已验证

- 小红书 **9.59（9590838）arm64**：iOS 27.0.1 真机验证通过，无崩溃。
- 小红书 **9.59.1（9591806）arm64**：已适配特征码（与 9.59 共用同一套规则），待真机验证。
- 其他版本：若启动后日志出现 `MISS` 或标记 `complete=false`，需按该版本更新 `patterns/patterns.json`。

## 注入与使用

> 需要已砸壳（无 FairPlay 加密）的 IPA。插件只应注入到你自己的测试副本。

1. 用 ESign / Feather / TrollFools 等工具把 `XHSLiquid.dylib` 注入小红书 `Payload/discover.app`（放入 `Frameworks/` 并添加 `LC_LOAD_DYLIB`），或用仓库脚本：

   ```bash
   python3 tools/inject_dylib.py /path/Payload/discover.app dist/XHSLiquid.dylib
   ```

   然后重新签名（dylib 与所有框架/扩展都要签）。

2. 安装后启动小红书；**双指长按屏幕 2 秒**呼出面板，打开「开启液态玻璃底栏」开关，按提示彻底退出并重新打开。
3. 也可以继续用「液态玻璃助手」：助手会识别插件标记并允许在 iOS 27.0.1 上开关；面板与助手改的是同一套配置，状态互通。
4. 关闭效果：在面板里关闭开关，或使用助手关闭；之后彻底退出小红书并重新打开。

## 构建与校验

```bash
CODESIGN_IDENTITY=- tools/build.sh
python3 tools/verify_patterns.py /path/to/discover
```

## 限制与风险

- 仅支持无加密的 arm64 / 64 位 Mach-O；不依赖越狱。
- 插件只绕过版本检查层，不能补出 iOS 27.1 才有的系统 API；27.1-only 页面/功能仍会被跳过。
- 仅用于技术研究与个人测试，请遵守当地法律与软件许可；由注入/重签导致的风险自负。

## 许可

GPL-3.0。


---

## English

**XHSLiquid** — Xiaohongshu Liquid Glass version-check bypass (standalone plugin)

GitHub: **https://github.com/zhosix/XHSLiquid** · Copyright © 2026 zhosix

Community:

- **QQ group: 1045595997** ([join link](https://qun.qq.com/universal-share/share?ac=1&authKey=68WjRxihKNF6h0Tiy3YRf38laumuG2iWqSZrljs%2FDKwlbXh3VdjMIr8sh6Q265Cx&busi_data=eyJncm91cENvZGUiOiIxMDQ1NTk1OTk3IiwidG9rZW4iOiIzR09ZT2t5OUNha2NUN1J3OUNTalBxaUJ2ZU13NW9QakNidDJRRWdRZnp5VmxidzBuWGNxRUpIUFN6QUR2MVVtIiwidWluIjoiOTE3NjM5OTUwIn0%3D&data=OaVYdY30H8XnRS8e4AAQ-WCIXe6GHpc23EtL1risW5EbjS003_o-Qvx90Ldgqm9eRgi1DVQ247bltYfuoLXR1A&svctype=4&tempid=h5_group_info))
- **Telegram: [@sidekitezhosix](https://t.me/sidekitezhosix)**

A standalone dylib that bypasses the 8 security checks related to the Liquid Glass tab bar in Xiaohongshu's iOS 27.1 version check, with a built-in **configuration panel (two-finger long press for 2 seconds)** to toggle the glass tab bar directly. It works together with Liquid Glass Helper, or on its own without the helper.

### Verified

- Xiaohongshu **9.59 (9590838) arm64**: verified on a real device (iOS 27.0.1), no crashes.
- Xiaohongshu **9.59.1 (9591806) arm64**: patterns adapted (shares the same rules as 9.59); on-device verification pending.
- Other versions: if the log shows `MISS` or the marker reads `complete=false` after launch, update `patterns/patterns.json` for that version.

### Injection & Usage

> Requires a decrypted (FairPlay-free) IPA. Inject the plugin only into your own test copy.

1. Inject `XHSLiquid.dylib` into Xiaohongshu `Payload/discover.app` with ESign / Feather / TrollFools or the bundled script (place it in `Frameworks/` and add `LC_LOAD_DYLIB`), or use the repo script:

   ```bash
   python3 tools/inject_dylib.py /path/Payload/discover.app dist/XHSLiquid.dylib
   ```

   Then re-sign (the dylib and all frameworks/extensions must be signed).

2. Install and launch Xiaohongshu; **two-finger long press the screen for 2 seconds** to open the panel, turn on “Enable Liquid Glass Tab Bar”, then fully quit and reopen as prompted.
3. You can also keep using Liquid Glass Helper: the helper detects the plugin marker and allows toggling on iOS 27.0.1; the panel and the helper edit the same configuration and stay in sync.
4. To turn it off: disable the switch in the panel, or turn it off in the helper; then fully quit Xiaohongshu and reopen.

### Build & Verify

```bash
CODESIGN_IDENTITY=- tools/build.sh
python3 tools/verify_patterns.py /path/to/discover
```

### Limitations & Risks

- Unencrypted arm64 / 64-bit Mach-O only; no jailbreak required.
- The plugin only bypasses the version-check layer and cannot supply system APIs that exist only in iOS 27.1; 27.1-only pages/features are still skipped.
- For technical research and personal testing only; follow local laws and software licenses. Risks from injection/re-signing are your own.

### License

GPL-3.0.
