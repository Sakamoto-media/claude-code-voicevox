# Claude Code 音声読み上げ機能

Claude Codeの応答を自動的にVOICEVOXで音声読み上げする機能です。

## 機能概要

- Claude Codeが応答を終えた時に自動的に音声で読み上げ
- VOICEVOXを使用した自然な日本語音声
- デフォルトは「ずんだもん」の声（1.5倍速再生）
- マークダウン記法を自動的にクリーンアップ
- 300文字単位でチャンク分割し、並列処理で高速化
- 2000文字を超える応答は自動的に切り詰め

## 必要なもの

- macOS
- Python 3（pyenv環境推奨）
- VOICEVOX（音声合成エンジン）
- `requests`モジュール（Python）

## セットアップ手順

### インストール方法の選択

このシステムには2つのインストール方法があります：

#### A. グローバルインストール（推奨）

**どのClaude Codeプロジェクトでも音声読み上げが使えるようにする方法**

```bash
./install_global.sh
```

このスクリプトは以下を自動的に行います：
- `~/claude-voice-output` にファイルをインストール
- `~/.claude/settings.json` にグローバル設定を追加
- 依存関係（Python、requests、VOICEVOX）を確認
- 既存設定のバックアップを作成

インストール後：
- Claude Codeを再起動
- どのプロジェクトでも音声読み上げが有効になります

アンインストール：
```bash
rm -rf ~/claude-voice-output
# ~/.claude/settings.json から Stopフック設定を削除
```

#### B. ローカルインストール（このプロジェクトのみ）

このリポジトリをクローンして、`.claude/settings.local.json` で設定済みの状態で使用します。
以下の手順でVOICEVOXをインストールするだけで利用可能です。

---

### 1. VOICEVOXのインストール

1. VOICEVOXをダウンロード・インストール
   - 公式サイト: https://voicevox.hiroshiba.jp/
   - または `./install_voicevox.sh` スクリプトを使用

2. VOICEVOXアプリを起動
   - 起動すると自動的にAPIサーバー（http://localhost:50021）が起動します
   - **Claude Code使用中は常にVOICEVOXを起動しておく必要があります**

### 2. 動作確認

VOICEVOXが正しく起動しているか確認：

```bash
curl http://localhost:50021/speakers
```

音声テスト：

```bash
cd 音声出力
./voicevox_tts.py "こんにちは、これはテストです"
```

### 3. Claude Codeフックの設定

このプロジェクトでは既に設定済みです。設定ファイルは `.claude/settings.local.json` にあります：

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/simple_hook_test.sh",
            "timeout": 360
          }
        ]
      }
    ]
  }
}
```

**重要**: `timeout: 360` の設定が必須です。デフォルトの60秒では長い応答の途中で切れてしまいます。

## 使用方法

### 基本的な使い方

1. VOICEVOXアプリを起動
2. Claude Codeを起動
3. 通常通り会話する
4. Claude Codeの応答が終わるたびに、自動的に音声で読み上げられます

### 音声キャラクターの変更

`simple_hook_test.sh` の95行目を編集：

```bash
# 現在の設定（ずんだもん）
['python3', '/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/voicevox_tts.py', '-s', '3'],

# 四国めたんに変更
['python3', '/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/voicevox_tts.py', '-s', '2'],

# 春日部つむぎに変更
['python3', '/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/voicevox_tts.py', '-s', '8'],

# No.7 アナウンスに変更
['python3', '/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/voicevox_tts.py', '-s', '30'],
```

利用可能な音声キャラクター一覧を確認：

```bash
./voicevox_tts.py --list
```

### 音声読み上げを一時的に無効化

`.claude/settings.local.json` のフック設定をコメントアウトまたは削除してください。

## ファイル構成

### メインファイル

- `simple_hook_test.sh` - **実際に動作しているStopフックスクリプト**
- `voicevox_tts.py` - VOICEVOX音声合成スクリプト
- `.claude/settings.local.json` - フック設定ファイル

### その他のファイル

- `install_global.sh` - **グローバルインストールスクリプト**（全プロジェクトで使用可能にする）
- `install_voicevox.sh` - VOICEVOXインストール支援スクリプト
- `IMPLEMENTATION.md` - 実装詳細と躓いた点のドキュメント
- `VOICEVOX_SETUP.md` - VOICEVOXセットアップガイド
- `VOICE_OPTIONS.md` - 音声オプションの詳細

## トラブルシューティング

### 音声が再生されない

1. **VOICEVOXが起動しているか確認**
   ```bash
   curl http://localhost:50021/speakers
   ```
   エラーが出る場合は、VOICEVOXアプリを起動してください。

2. **ログファイルを確認**
   ```bash
   cat /Users/sakamotoryouken/Desktop/MCP/会話/音声出力/hook_debug2.log
   ```

3. **macOSの音量設定を確認**

4. **Pythonモジュールが正しくインストールされているか確認**
   ```bash
   python3 -c "import requests; print('OK')"
   ```

### pyenv環境の問題

フックスクリプトはpyenvのPython環境を使用します。`~/.pyenv/shims/python3`が存在することを確認してください。

### 「requests module not found」エラー

pyenv環境に`requests`をインストール：

```bash
pip install requests
```

## 高度な使用方法

### VOICEVOXを単体で使用

```bash
# 基本的な使い方
./voicevox_tts.py "読み上げたいテキスト"

# スピーカーIDを指定
./voicevox_tts.py "テキスト" -s 2

# 話速を変更
./voicevox_tts.py "テキスト" -r 1.2

# 標準入力から読み込み
echo "テキスト" | ./voicevox_tts.py -s 3
```

### デバッグモード

デバッグログは自動的に `hook_debug2.log` に記録されます：

```bash
tail -f /Users/sakamotoryouken/Desktop/MCP/会話/音声出力/hook_debug2.log
```

## 技術的な詳細

### フックの動作

1. Claude CodeがStopイベントを発火（応答完了時）
2. `simple_hook_test.sh` が実行される
3. トランスクリプトファイルから最新のアシスタントメッセージを抽出
4. マークダウン記法をクリーンアップ
5. VOICEVOXで音声合成
6. `afplay`コマンドで音声を再生

### トランスクリプト形式

Claude Codeのトランスクリプトは以下の形式：

```json
{
  "type": "assistant",
  "message": {
    "role": "assistant",
    "content": [
      {"type": "text", "text": "応答テキスト"}
    ]
  }
}
```

## 主な音声キャラクター

| ID | キャラクター | 特徴 |
|----|------------|------|
| 3 | ずんだもん | かわいい声（デフォルト） |
| 2 | 四国めたん | 落ち着いた女性の声 |
| 8 | 春日部つむぎ | 自然な女性の声 |
| 30 | No.7 アナウンス | 落ち着いたアナウンス風 |
| 1 | ずんだもん あまあま | 甘い声 |
| 13 | 青山龍星 | 男性の声 |

完全なリストは `./voicevox_tts.py --list` で確認できます。

## 制限事項

- 応答が2000文字を超える場合は自動的に切り詰められます
- VOICEVOXが起動していない場合、音声は再生されません（エラーにはなりません）
- コードブロックなどのマークダウン記法は自動的に削除されます
- 300文字単位でチャンク分割されるため、途中で一瞬の間が入ります
- 推奨文字数: 500-1500文字（処理時間1-4分程度）

## 詳細な技術ドキュメント

システムの実装詳細、躓いた点、パフォーマンスデータなどは `IMPLEMENTATION.md` を参照してください。

## ライセンス

このプロジェクトは個人利用を目的としています。

VOICEVOXの利用規約については公式サイトを確認してください：
https://voicevox.hiroshiba.jp/term/
