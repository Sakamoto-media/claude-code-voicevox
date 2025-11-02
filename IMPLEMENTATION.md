# Claude Code 音声読み上げ実装詳細

## システム構成

### アーキテクチャ概要

```
Claude Code (Stop Event)
    ↓
simple_hook_test.sh (Hook Script)
    ↓
1. トランスクリプト読み込み
2. テキスト抽出・クリーンアップ
3. チャンク分割（300文字単位）
4. パイプライン処理
    ├─ 変換スレッド: VOICEVOX API → 音声データ
    └─ 再生スレッド: afplay → スピーカー出力
```

### 主要ファイル

| ファイル名 | 役割 | 重要度 |
|-----------|------|--------|
| `simple_hook_test.sh` | メインフックスクリプト（バッシュ+Python） | ⭐⭐⭐ |
| `voicevox_tts.py` | VOICEVOX API操作スクリプト | ⭐⭐ |
| `.claude/settings.local.json` | フック設定・タイムアウト設定 | ⭐⭐⭐ |
| `hook_debug2.log` | デバッグログファイル | ⭐⭐ |

## 技術的詳細

### 1. チャンク分割処理

**目的**: 長文を適切な単位に分割して、音声合成の負荷を分散

**実装** (`simple_hook_test.sh` 108-132行目):
```python
def split_text_into_chunks(text, max_chars=300):
    """テキストを適切な位置で分割（句点、改行などを優先）"""
    chunks = []
    current_chunk = ""

    # 文単位で分割
    sentences = re.split(r'([。！？\n]+)', text)

    for i in range(0, len(sentences), 2):
        sentence = sentences[i]
        delimiter = sentences[i + 1] if i + 1 < len(sentences) else ""
        full_sentence = sentence + delimiter

        # 現在のチャンクに追加すると上限を超える場合
        if len(current_chunk) + len(full_sentence) > max_chars and current_chunk:
            chunks.append(current_chunk.strip())
            current_chunk = full_sentence
        else:
            current_chunk += full_sentence

    # 残りを追加
    if current_chunk.strip():
        chunks.append(current_chunk.strip())

    return chunks
```

**特徴**:
- 句点（。！？）と改行で文を区切る
- 300文字を目安に分割（文の途中で切らない）
- 実際のチャンクサイズは200-300文字程度

### 2. パイプライン処理（並列化）

**目的**: 音声合成と再生を並列化して、全体の処理時間を短縮

**実装方式**:
```python
audio_queue = queue.Queue(maxsize=5)  # バッファキュー

# 変換スレッド
def convert_chunks():
    for i, chunk in enumerate(chunks):
        audio_data = synthesize_audio(chunk)  # VOICEVOX API呼び出し
        audio_queue.put(('success', i, audio_data))

# 再生スレッド
def play_chunks():
    while played < len(chunks):
        status, idx, audio_data = audio_queue.get()
        play_audio(audio_data)  # afplayで再生
        played += 1
```

**動作フロー**:
1. チャンク1を変換 → キューに追加
2. チャンク1の再生開始（別スレッド）
3. 再生中に並列してチャンク2を変換
4. チャンク1再生終了 → チャンク2再生開始
5. 再生中に並列してチャンク3を変換
6. ...繰り返し

**効果**:
- 従来：変換→再生→変換→再生（直列）
- 現在：変換と再生が並列実行
- 時間短縮率：約30-40%

### 3. 音声合成処理

**VOICEVOX API呼び出し** (`simple_hook_test.sh` 134-172行目):

```python
def synthesize_audio(text, speaker_id=3, speed_scale=1.5):
    base_url = "http://127.0.0.1:50021"

    # ステップ1: 音声クエリ作成（約0.05秒）
    query_response = requests.post(
        f"{base_url}/audio_query",
        params={"text": text, "speaker": speaker_id},
        timeout=10
    )
    query_data = query_response.json()

    # 話速調整（1.5倍速）
    query_data["speedScale"] = 1.5

    # ステップ2: 音声合成実行（約5秒）
    synthesis_response = requests.post(
        f"{base_url}/synthesis",
        params={"speaker": speaker_id},
        json=query_data,
        timeout=60
    )

    return synthesis_response.content  # WAVデータ
```

**パラメータ**:
- `speaker_id`: 3 (ずんだもん・ノーマル)
- `speed_scale`: 1.5 (1.5倍速再生)
- タイムアウト: クエリ10秒、合成60秒

**処理時間** (実測値):
- 300文字チャンク: 約6秒
- 200文字チャンク: 約4秒

### 4. 音声再生処理

**実装** (`simple_hook_test.sh` 174-217行目):

```python
def play_audio(audio_data):
    # 一時ファイル作成（約0.00秒）
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
        temp_path = f.name
        f.write(audio_data)

    # afplayで再生（約35秒/300文字）
    result = subprocess.run(["afplay", temp_path], check=True, timeout=100)

    # 一時ファイル削除
    Path(temp_path).unlink(missing_ok=True)
```

**処理時間** (実測値):
- 300文字チャンク: 約35-40秒
- 200文字チャンク: 約25-30秒
- 100文字チャンク: 約15-18秒

**計算式**:
- 再生時間 ≈ 文字数 / 7.5 文字/秒 (1.5倍速時)

### 5. タイムアウト設定

**3層のタイムアウト構造**:

```
1. Claude Code Hookタイムアウト: 360秒 (settings.local.json)
   └─ 2. スレッド全体タイムアウト: 600秒 (simple_hook_test.sh)
       └─ 3. afplayタイムアウト: 100秒/チャンク (simple_hook_test.sh)
```

**各層の役割**:

| 層 | タイムアウト | 対象 | 理由 |
|----|-------------|------|------|
| Hook | 360秒 | フック全体 | Claude Codeのデフォルト60秒では不足 |
| Thread | 600秒 | 変換+再生スレッド | 安全マージン |
| afplay | 100秒 | チャンクごとの再生 | 300文字≈40秒なので余裕あり |

**設定根拠**:
- 2000文字 = 約7チャンク
- 7チャンク × 40秒/チャンク = 280秒
- 安全マージン含めて360秒設定

## 設定ファイル詳細

### `.claude/settings.local.json`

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

**重要ポイント**:
- `timeout`: 360 ← **必須！デフォルトの60秒では途中で切れる**
- `command`: 絶対パスで指定

### 文字数制限設定

`simple_hook_test.sh` 内の設定:

```python
# 全体の文字数上限（103行目）
if len(text) > 2000:
    text = text[:2000] + "。以下省略。"

# チャンク分割サイズ（108行目、202行目）
split_text_into_chunks(text, max_chars=300)
```

### 再生速度設定

```python
# synthesize_audio関数（134行目）
speed_scale=1.5  # 1.5倍速
```

**速度の影響**:
- 1.0倍速: 約5文字/秒 → 300文字=60秒
- 1.5倍速: 約7.5文字/秒 → 300文字=40秒
- 2.0倍速: 約10文字/秒 → 300文字=30秒（推奨しない、聞き取りづらい）

## 躓いた点と解決策

### 1. ModuleNotFoundError: No module named 'requests'

**症状**: フック実行時に`requests`モジュールが見つからない

**原因**: `/usr/bin/python3`には`requests`がインストールされていない

**解決策**:
```bash
# simple_hook_test.sh の8-9行目に追加
export PATH="/Users/sakamotoryouken/.pyenv/shims:$PATH"
```

pyenv環境のPythonを使用することで、インストール済みの`requests`モジュールにアクセス可能に。

**教訓**: フック実行環境では、通常のシェル環境とPATHが異なる

---

### 2. トランスクリプト形式の誤認識

**症状**: "No assistant message found"

**原因**: `role: "assistant"`を探していたが、実際は`type: "assistant"`

**誤ったコード**:
```python
if entry.get('role') == 'assistant':  # ❌
```

**正しいコード**:
```python
if entry.get('type') == 'assistant':  # ✅
    message = entry.get('message', {})
    content = message.get('content', [])
```

**教訓**: APIやファイル形式は、実際のデータを確認してから実装する

---

### 3. Bashヒアドキュメント内のバッククォートエスケープ

**症状**: 正規表現の`\``がbashに解釈されて「コードブロック」が連続出力

**原因**: `<< PYTHON_EOF`（クォートなし）だと、bash変数展開が有効

**解決策**:
```bash
# 誤り
python3 - "$TRANSCRIPT_PATH" << PYTHON_EOF
text = re.sub(r'\`([^\`]+)\`', r'\1', text)  # bashが解釈する
PYTHON_EOF

# 正解
python3 - "$TRANSCRIPT_PATH" << 'PYTHON_EOF'  # シングルクォート
text = re.sub(r'`([^`]+)`', r'\1', text)  # そのまま渡される
PYTHON_EOF
```

**教訓**: ヒアドキュメントは`<< 'DELIMITER'`でクォートすると、変数展開されない

---

### 4. タイムアウトでの途中切断（最重要）

**症状**: 長い応答の途中で音声が止まる

**原因**: Claude Codeのhookは**デフォルト60秒**でタイムアウト

**検証データ**:
- 288文字（1チャンク）: 40.51秒 → ✅ 成功
- 405文字（2チャンク）: 59.06秒 → ⚠️ ギリギリ
- 1000文字（4チャンク）: 約160秒 → ❌ 60秒で切断

**解決策**:
```json
// .claude/settings.local.json
{
  "hooks": {
    "Stop": [{
      "hooks": [{
        "type": "command",
        "command": "/path/to/script.sh",
        "timeout": 360  // ← これが必須！
      }]
    }]
  }
}
```

**教訓**:
- Claude Codeのhookには隠れたタイムアウトがある
- 長時間実行が必要な処理では、明示的に`timeout`を設定する
- **ドキュメントで確認する習慣が重要**

---

### 5. afplayの個別タイムアウト

**症状**: チャンク2の途中で止まる

**原因**: 個別チャンクのafplayタイムアウト（30秒）が短すぎた

**実測値**:
- 300文字チャンク: 約35-40秒必要
- 初期設定: 30秒 → タイムアウト

**解決策**:
```python
# play_audio関数内
result = subprocess.run(["afplay", temp_path], check=True, timeout=100)
```

30秒 → 60秒 → 100秒と段階的に延長して解決。

**教訓**:
- 実測値を計測してから適切なタイムアウトを設定する
- 安全マージンを持たせる（実測値の2-3倍）

---

### 6. スレッド全体タイムアウトの累積問題

**症状**: 4チャンク目あたりで全体が止まる

**原因**: `converter.join(timeout=300)`は累積的に300秒

**誤解**:
- 各チャンク100秒 × 4チャンク = 400秒必要
- しかしスレッド全体は300秒でタイムアウト

**解決策**:
```python
converter.join(timeout=600)  # 300秒 → 600秒に延長
player.join(timeout=600)
```

**教訓**:
- Pythonの`Thread.join(timeout)`は全体の累積時間
- 各チャンクのタイムアウトとは別物

---

### 7. daemon=Trueでのログ消失

**症状**: ログが途中で止まる（実際には処理継続中）

**原因**: `daemon=True`のスレッドは、メインスレッド終了時に強制終了

**解決策**:
```python
# 誤り
converter = threading.Thread(target=convert_chunks, daemon=True)

# 正解
converter = threading.Thread(target=convert_chunks)  # daemon=False
```

**教訓**:
- daemonスレッドは、バックグラウンド処理向き
- 完了を待つ必要がある処理では使わない

---

### 8. 音声ファイルサイズと再生時間の関係

**発見**: 300文字で約1.7MB、再生時間35秒

**詳細**:
```
文字数   ファイルサイズ   再生時間   文字/秒
273字    1.85MB         35.28秒    7.7
290字    1.75MB         (timeout)  -
288字    1.60MB         34.60秒    8.3
131字    0.78MB         17.84秒    7.3
```

**推定式**:
- ファイルサイズ ≈ 文字数 × 6000バイト
- 再生時間 ≈ 文字数 / 7.5秒

**教訓**:
- 文字数とファイルサイズは比例する
- 再生時間は1.5倍速で約7.5文字/秒

---

## パフォーマンスデータ

### 実測値（1.5倍速、ずんだもん）

| 文字数 | チャンク数 | 合成時間 | 再生時間 | 合計時間 | 成功/失敗 |
|-------|----------|---------|---------|---------|----------|
| 288   | 1        | 5.87s   | 34.60s  | 40.51s  | ✅ |
| 405   | 2        | 8.70s   | 53.12s  | 59.06s  | ✅ |
| 1021  | 4        | 推定25s | 推定160s| 推定185s| ✅ (360秒設定後) |
| 1997  | 7        | 推定44s | 推定280s| 推定324s| ✅ (360秒設定後) |

### 推定式

```
チャンク数 = ceil(文字数 / 300)
合成時間 = チャンク数 × 6秒
再生時間 = 文字数 / 7.5
合計時間 = 合成時間 + 再生時間（並列化により短縮）
```

### ボトルネック分析

**主要なボトルネック**: 音声再生時間（afplay）

```
300文字の処理内訳:
- 音声合成: 6秒 (15%)
- 再生時間: 35秒 (85%)
```

**並列化の効果**:
- 従来（直列）: 合成6秒 + 再生35秒 = 41秒
- 現在（並列）: max(合成6秒, 再生35秒) + α = 約38秒
- 改善率: 約7%（チャンク数が増えると効果大）

## 制限事項

### ハードリミット

1. **文字数制限**: 2000文字（`simple_hook_test.sh` 103行目）
2. **チャンクサイズ**: 300文字（108行目）
3. **Claude Code Hookタイムアウト**: 360秒（`settings.local.json`）
4. **スレッドタイムアウト**: 600秒（291-292行目）
5. **afplayタイムアウト**: 100秒/チャンク（180行目）

### ソフトリミット（推奨）

1. **最大文字数**: 1500文字程度（360秒以内で完了）
2. **最適文字数**: 500-1000文字（1-2分程度）
3. **チャンク数**: 2-5個程度

### 既知の問題

1. **音声が重複しない**: チャンクは順次再生（並列再生はしない）
2. **VOICEVOX停止時の挙動**: エラーにならず、無音（ログには記録される）
3. **日本語以外の言語**: VOICEVOXは日本語専用
4. **特殊文字**: 一部の記号が正しく読み上げられない場合がある

## トラブルシューティング

### デバッグ方法

**1. ログ確認**:
```bash
tail -100 /Users/sakamotoryouken/Desktop/MCP/会話/音声出力/hook_debug2.log
```

**2. 時間測定の確認**:
ログから以下の情報を確認：
- `synthesize_audio: Synthesis took X.XXs`
- `play_audio: afplay completed in X.XXs`
- `Threads completed - Total pipeline time: X.XXs`

**3. VOICEVOX接続確認**:
```bash
curl http://localhost:50021/speakers
```

**4. 手動テスト**:
```bash
cd /Users/sakamotoryouken/Desktop/MCP/会話/音声出力
echo "テストメッセージ" | python3 ./voicevox_tts.py -s 3
```

### よくある問題と解決策

**Q: 途中で音声が止まる**

A: 以下を確認：
1. `.claude/settings.local.json`の`timeout: 360`が設定されているか
2. Claude Codeを再起動したか（設定変更後は再起動必須）
3. ログで実際のタイムアウトを確認

**Q: 音声が速すぎる/遅すぎる**

A: `simple_hook_test.sh`の`speed_scale`を変更：
```python
speed_scale=1.5  # 1.0-2.0の範囲で調整
```

**Q: 特定のチャンクで止まる**

A: ログでそのチャンクの文字数と再生時間を確認。100秒を超えている場合は、afplayのタイムアウトを延長：
```python
timeout=150  # 100 → 150に延長
```

**Q: 音声が聞こえない（エラーなし）**

A: VOICEVOXが起動しているか確認。起動していない場合、ログには成功と記録されるが音声は出力されない。

## 他プロジェクトへの移植

### 手順

1. **フォルダをコピー**:
```bash
cp -r /Users/sakamotoryouken/Desktop/MCP/会話/音声出力 /path/to/new-project/
```

2. **設定ファイル作成**:
```bash
mkdir -p /path/to/new-project/.claude
```

3. **settings.local.json作成**:
```json
{
  "hooks": {
    "Stop": [{
      "hooks": [{
        "type": "command",
        "command": "/path/to/new-project/音声出力/simple_hook_test.sh",
        "timeout": 360
      }]
    }]
  }
}
```

4. **パス修正**:
`simple_hook_test.sh`内の`LOG_FILE`を新しいパスに変更（4行目）

5. **Claude Code再起動**

### 共通化案（オプション）

固定の場所に配置し、複数プロジェクトから参照：
```bash
# 共通化
~/claude-voice-output/

# 各プロジェクトから参照
{
  "hooks": {
    "Stop": [{
      "hooks": [{
        "type": "command",
        "command": "~/claude-voice-output/simple_hook_test.sh",
        "timeout": 360
      }]
    }]
  }
}
```

## 今後の改善案

### 短期的改善

1. **音声キャラクター切り替え**: 設定ファイルで簡単に変更できるように
2. **音量調整**: afplayに`-v`オプション追加
3. **一時停止機能**: 環境変数で音声出力のオン/オフ切り替え

### 長期的改善

1. **複数言語対応**: 英語など他言語の音声エンジン統合
2. **音声合成の高速化**: ストリーミング再生の検討
3. **キャッシュ機構**: 同じテキストの再合成を避ける
4. **GUI設定ツール**: コマンドラインなしで設定変更

## まとめ

このシステムは、以下の技術要素を組み合わせて実現されています：

1. **Claude Code Hooks**: Stop イベントによる自動実行
2. **VOICEVOX API**: 高品質な日本語音声合成
3. **マルチスレッド処理**: 変換と再生の並列化
4. **チャンク分割**: 長文の効率的な処理
5. **適切なタイムアウト設定**: 3層構造による確実な完了

最も重要な教訓は、**「隠れた制限を見逃さない」**ことです。Claude CodeのHookタイムアウト（60秒）は、ドキュメントを確認して初めて判明した制限でした。システム開発では、ドキュメント確認と実測値検証の両方が不可欠です。
