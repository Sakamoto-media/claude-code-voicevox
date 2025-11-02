# VOICEVOXセットアップガイド

VOICEVOXを使って、より自然な日本語音声を実現します。

## 方法1: VOICEVOX GUIアプリ（推奨・最も簡単）

### 手順

1. **VOICEVOXをダウンロード**

   以下のURLから最新版をダウンロード：
   ```
   https://github.com/VOICEVOX/voicevox/releases/latest
   ```

   または、直接ダウンロード（macOS ARM64版）：
   ```
   https://github.com/VOICEVOX/voicevox/releases/download/0.25.0/VOICEVOX.0.25.0-arm64.dmg
   ```

2. **インストール**
   - ダウンロードした`.dmg`ファイルを開く
   - VOICEVOXアプリをApplicationsフォルダにドラッグ

3. **VOICEVOXを起動**
   - Applicationsフォルダから「VOICEVOX」を起動
   - 初回起動時、利用規約に同意
   - 起動すると、自動的にAPIサーバーが `http://localhost:50021` で起動

4. **動作確認**
   ```bash
   curl http://localhost:50021/speakers
   ```

   キャラクター一覧が表示されればOK！

### 利点
- GUIで音声を確認しながら調整できる
- インストールが簡単
- 複数のキャラクター音声が使える
- 常駐させてAPIとして使用可能

---

## 方法2: Docker版（技術的）

### 前提条件
- Docker Desktopがインストール済み
- Docker Desktopが起動している

### 手順

1. **Docker Desktopを起動**

2. **VOICEVOX ENGINEを起動**
   ```bash
   docker run -d -p 50021:50021 \
     --name voicevox_engine \
     voicevox/voicevox_engine:cpu-ubuntu20.04-latest
   ```

3. **動作確認**
   ```bash
   curl http://localhost:50021/speakers
   ```

### 利点
- GUIが不要
- バックグラウンドで実行可能
- リソース効率が良い

### 停止・再起動

```bash
# 停止
docker stop voicevox_engine

# 再起動
docker start voicevox_engine

# 削除
docker rm -f voicevox_engine
```

---

## セットアップ後

どちらの方法でも、セットアップ完了後は以下のスクリプトを実行してテストできます：

```bash
# VOICEVOXのテスト
./voicevox_test.py

# Claude CodeでVOICEVOXを使用
# stop_hook_voicevox.pyが自動的に使用されます
```

---

## トラブルシューティング

### APIサーバーに接続できない

```bash
# ポート50021が使用されているか確認
lsof -i :50021

# VOICEVOXが起動しているか確認（GUI版）
ps aux | grep -i voicevox

# Dockerコンテナが起動しているか確認（Docker版）
docker ps | grep voicevox
```

### 「接続が拒否されました」エラー

- VOICEVOX GUIが起動しているか確認
- または、Dockerコンテナが起動しているか確認

---

## 次のステップ

1. 上記のいずれかの方法でVOICEVOXをインストール・起動
2. 起動確認後、私に教えてください
3. VOICEVOX用のスクリプトを設定します

どちらの方法を選びますか？
