#!/bin/bash
# Claude Codeの出力を音声で読み上げるラッパースクリプト

# スクリプトのディレクトリを取得
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TTS_SCRIPT="${SCRIPT_DIR}/text_to_speech.py"

# 音声設定
VOICE="${VOICE:-Kyoko}"
RATE="${RATE:-200}"

# 一時ファイル
TEMP_OUTPUT=$(mktemp)

# クリーンアップ関数
cleanup() {
    rm -f "$TEMP_OUTPUT"
}
trap cleanup EXIT

# Claude Codeの出力をキャプチャして表示と音声読み上げの両方を行う
# teeコマンドで出力を画面と一時ファイルの両方に送る
echo "Claude Codeを起動します（音声読み上げ有効）..."
echo "音声: $VOICE, 速度: $RATE"
echo "---"

# 注: この部分は実際のClaude Codeの起動方法に合わせて調整が必要
# ここでは例として、ユーザーの入力をエコーして読み上げる簡易版を示します

while IFS= read -r -p "You: " user_input; do
    if [[ "$user_input" == "exit" || "$user_input" == "quit" ]]; then
        break
    fi

    # ここでClaude Codeに入力を送る
    # 実際の実装では、Claude Codeとの統合が必要

    # デモ用: 入力をそのまま「応答」として扱う
    response="了解しました: $user_input"
    echo "Claude: $response"

    # 音声で読み上げ
    python3 "$TTS_SCRIPT" "$response" -v "$VOICE" -r "$RATE"
done

echo "終了しました。"
