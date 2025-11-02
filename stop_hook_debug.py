#!/usr/bin/env python3
"""
Debug版 Stop Hook
"""

import json
import sys
import os
from datetime import datetime

# ログファイルのパス
LOG_FILE = "/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/hook_debug.log"

try:
    # stdinからJSONを読み取り
    input_data = json.loads(sys.stdin.read())

    # ログに記録
    with open(LOG_FILE, 'a') as f:
        f.write(f"\n{'='*60}\n")
        f.write(f"Time: {datetime.now().isoformat()}\n")
        f.write(f"Hook triggered!\n")
        f.write(f"Input data: {json.dumps(input_data, indent=2)}\n")

    sys.exit(0)

except Exception as e:
    with open(LOG_FILE, 'a') as f:
        f.write(f"\n{'='*60}\n")
        f.write(f"Time: {datetime.now().isoformat()}\n")
        f.write(f"ERROR: {e}\n")
    sys.exit(0)
