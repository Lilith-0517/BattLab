# BattLab

读取 iOS 系统每天生成的本地分析日志，在手机上直接看电池底层遥测，不连电脑、不跑捷径、纯只读。

## 能看什么

- **真实容量保持**：当前满充 ÷ 历史峰值，永远 ≤100%，不看设置里封顶的虚标值
- **循环次数、电芯内阻（Ra）、满充 / 原始 / 设计容量、Qmax**
- **验机相关**：电芯是否原装（`BatterySerialChanged`）、意外关机次数、安全事件计数
- **历史趋势**：满充容量曲线、每日电量区间
- **全部底层字段**一键复制

数据来自 `/private/var/mobile/Library/Logs/CrashReporter/` 里的 `Analytics-*` 日志，对应「设置 → 隐私与安全性 → 分析与改进」。应用只读取、不写入任何系统文件，无变砖风险。

## 访问方式

通过 [hotd0g](https://github.com/lostfnm/hotd0g) 取得 `mobile Library` 的只读沙盒扩展，自签、无 App Group 也能用，支持 iOS 15.0 – 27.3 RC。

## 构建

需要 [XcodeGen](https://github.com/yonsson/XcodeGen)：

```sh
xcodegen generate
xcodebuild -project BattLab.xcodeproj -scheme BattLab \
  -configuration Release -sdk iphoneos ARCHS=arm64 \
  CODE_SIGNING_ALLOWED=NO
```

产物是未签名 `.app`，自签打包成 ipa 后安装。CI 每次推送会自动产出未签名 ipa，见 Actions 里的构建产物。

## 鸣谢

- [hotd0g](https://github.com/lostfnm/hotd0g) — Simon Münch (lostfnm)

## 许可

GPL-3.0，见 [LICENSE](LICENSE)。
