#!/bin/bash
# 完全Bash版 Stop Hook

LOG_FILE="/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/bash_hook_debug.log"

# ログ関数
log() {
    echo "[$(date -Iseconds)] $1" >> "$LOG_FILE"
}

log "============================================================"
log "Bash Stop hook started"

# stdinからJSONを読み取る
INPUT=$(cat)
log "Received input: $INPUT"

# transcript_pathを抽出
TRANSCRIPT_PATH=$(echo "$INPUT" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data.get('transcript_path', ''))")
log "Transcript path: $TRANSCRIPT_PATH"

if [ -z "$TRANSCRIPT_PATH" ]; then
    log "ERROR: No transcript path"
    exit 0
fi

# 最新のアシスタントメッセージを抽出（Pythonを使用）
MESSAGE=$(python3 << 'PYTHON_EOF'
import json
import sys

transcript_path = sys.argv[1]

try:
    with open(transcript_path, 'r') as f:
        lines = f.readlines()

    for line in reversed(lines):
        try:
            entry = json.loads(line.strip())
            if entry.get('role') == 'assistant':
                content = entry.get('content', [])
                if isinstance(content, list):
                    text_parts = []
                    for block in content:
                        if isinstance(block, dict) and block.get('type') == 'text':
                            text_parts.append(block.get('text', ''))
                    if text_parts:
                        print('\n'.join(text_parts)[:500])
                        break
        except:
            continue
except Exception as e:
    print(f"ERROR: {e}", file=sys.stderr)
PYTHON_EOF
"$TRANSCRIPT_PATH")

log "Extracted message length: ${#MESSAGE}"
log "Message preview: ${MESSAGE:0:100}"

if [ -z "$MESSAGE" ]; then
    log "ERROR: No message extracted"
    exit 0
fi

# VOICEVOXで音声合成・再生
log "Calling voicevox_tts.py..."
echo "$MESSAGE" | /usr/bin/python3 "/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/voicevox_tts.py" -s 3 >> "$LOG_FILE" 2>&1

log "Speech completed"
log "Bash Stop hook completed"

exit 0
