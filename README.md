# drift-swiftplayground

macOS のスクリーンセーバー「Drift」を SwiftUI の `Canvas` で再現する iPad アプリ。外部ライブラリと画像は不使用。

## 起動

1. リポジトリを iPad にダウンロードして展開する。
2. `Drift.swiftpm` を Swift Playground 4.7 以降で開き、実行する（iPadOS 17 以降）。

開けない場合は新規アプリを作り、`Drift.swiftpm` 内の `Package.swift` 以外のファイルを移す。

## 操作

- タップ: 操作パネルの表示 / 非表示
- なぞる: 渦を起こす

## テスト

`Models` と `Engine` は Mac / Linux でテストできる。

```bash
swift test
```
