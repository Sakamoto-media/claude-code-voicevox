#!/bin/bash
# Claude Code音声読み上げ機能のグローバルインストールスクリプト
# どのプロジェクトでも音声読み上げが使えるようになります

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="$HOME/claude-voice-output"
CLAUDE_SETTINGS="$HOME/.claude/settings.json"

echo "=========================================="
echo "Claude Code 音声読み上げ - グローバルインストール"
echo "=========================================="
echo ""

# 依存関係チェック
echo "1. 依存関係を確認中..."

# Pythonチェック
if ! command -v python3 &> /dev/null; then
    echo "❌ エラー: Python3が見つかりません"
    exit 1
fi
echo "✓ Python3: $(python3 --version)"

# requestsモジュールチェック
if ! python3 -c "import requests" 2>/dev/null; then
    echo "⚠️  requestsモジュールがインストールされていません"
    echo "インストール中..."
    pip3 install requests
fi
echo "✓ requestsモジュール"

# VOICEVOXチェック
if ! curl -s http://localhost:50021/speakers > /dev/null 2>&1; then
    echo "⚠️  VOICEVOXが起動していません"
    echo ""
    echo "VOICEVOXをインストール・起動してください："
    echo "  1. https://voicevox.hiroshiba.jp/ からダウンロード"
    echo "  2. アプリケーションを起動"
    echo "  3. このスクリプトを再実行"
    echo ""
    read -p "VOICEVOXを起動してから続行しますか？ (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "インストールを中止しました"
        exit 1
    fi

    # 再チェック
    if ! curl -s http://localhost:50021/speakers > /dev/null 2>&1; then
        echo "❌ VOICEVOXが起動していません。起動してから再実行してください。"
        exit 1
    fi
fi
echo "✓ VOICEVOX起動中"

echo ""
echo "2. ファイルをインストール中..."

# インストールディレクトリ作成
if [ -d "$INSTALL_DIR" ]; then
    echo "⚠️  既存のインストールが見つかりました: $INSTALL_DIR"
    read -p "上書きしますか？ (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo "インストールを中止しました"
        exit 1
    fi
    rm -rf "$INSTALL_DIR"
fi

mkdir -p "$INSTALL_DIR"
echo "✓ インストールディレクトリ作成: $INSTALL_DIR"

# ファイルをコピー
cp "$SCRIPT_DIR/simple_hook_test.sh" "$INSTALL_DIR/"
cp "$SCRIPT_DIR/voicevox_tts.py" "$INSTALL_DIR/"
cp "$SCRIPT_DIR/README.md" "$INSTALL_DIR/"
cp "$SCRIPT_DIR/IMPLEMENTATION.md" "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/simple_hook_test.sh"
chmod +x "$INSTALL_DIR/voicevox_tts.py"
echo "✓ ファイルをコピー"

# ログファイルパスを更新
sed -i.bak "s|/Users/sakamotoryouken/Desktop/MCP/会話/音声出力|$INSTALL_DIR|g" "$INSTALL_DIR/simple_hook_test.sh"
rm -f "$INSTALL_DIR/simple_hook_test.sh.bak"
echo "✓ パス設定を更新"

echo ""
echo "3. Claude Code設定を更新中..."

# Claude設定ディレクトリ作成
mkdir -p "$HOME/.claude"

# 既存の設定を読み込むか新規作成
if [ -f "$CLAUDE_SETTINGS" ]; then
    echo "✓ 既存の設定ファイルを検出"

    # Stopフックが既に設定されているかチェック
    if grep -q '"Stop"' "$CLAUDE_SETTINGS" 2>/dev/null; then
        echo "⚠️  既存のStopフック設定が見つかりました"
        echo ""
        echo "現在の設定:"
        grep -A 10 '"Stop"' "$CLAUDE_SETTINGS" || true
        echo ""
        read -p "音声読み上げフックを追加しますか？ (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            echo "⚠️  設定を変更しませんでした"
            echo "手動で設定する場合は、以下を ~/.claude/settings.json に追加してください："
            echo ""
            cat << 'EOFCONFIG'
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/claude-voice-output/simple_hook_test.sh",
            "timeout": 360
          }
        ]
      }
    ]
  }
}
EOFCONFIG
            echo ""
            echo "インストール先: $INSTALL_DIR"
            exit 0
        fi
    fi

    # バックアップ作成
    cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.backup.$(date +%Y%m%d_%H%M%S)"
    echo "✓ 既存設定のバックアップを作成"
fi

# 設定ファイルを作成/更新
cat > "$CLAUDE_SETTINGS" << EOFCONFIG
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "$INSTALL_DIR/simple_hook_test.sh",
            "timeout": 360
          }
        ]
      }
    ]
  }
}
EOFCONFIG

echo "✓ Claude Code設定を更新"

echo ""
echo "=========================================="
echo "✅ インストール完了！"
echo "=========================================="
echo ""
echo "インストール先: $INSTALL_DIR"
echo "設定ファイル: $CLAUDE_SETTINGS"
echo ""
echo "次のステップ："
echo "  1. Claude Codeを再起動してください"
echo "  2. VOICEVOXが起動していることを確認してください"
echo "  3. どのプロジェクトでも音声読み上げが有効になります"
echo ""
echo "アンインストール方法："
echo "  rm -rf $INSTALL_DIR"
echo "  ~/.claude/settings.json から Stopフック設定を削除"
echo ""
echo "詳しい使い方:"
echo "  cat $INSTALL_DIR/README.md"
echo ""
