#!/usr/bin/env python3
"""
詳細ログ付きStop Hook
"""

import json
import sys
import subprocess
import os
from pathlib import Path
import re
import requests
import tempfile
from datetime import datetime

LOG_FILE = "/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/voice_hook_debug.log"

def log(message):
    """ログを記録"""
    with open(LOG_FILE, 'a') as f:
        f.write(f"[{datetime.now().isoformat()}] {message}\n")

def extract_latest_assistant_message(transcript_path):
    """トランスクリプトファイルから最新のアシスタント応答を抽出"""
    try:
        log(f"Reading transcript: {transcript_path}")
        transcript_path = Path(transcript_path).expanduser()
        if not transcript_path.exists():
            log(f"ERROR: Transcript file not found: {transcript_path}")
            return None

        with open(transcript_path, 'r', encoding='utf-8') as f:
            lines = f.readlines()

        log(f"Transcript has {len(lines)} lines")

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
                            result = '\n'.join(text_parts)
                            log(f"Extracted message length: {len(result)} chars")
                            log(f"First 100 chars: {result[:100]}")
                            return result
                    elif isinstance(content, str):
                        log(f"Extracted string message length: {len(content)} chars")
                        return content
            except json.JSONDecodeError as e:
                log(f"JSON decode error: {e}")
                continue

        log("No assistant message found in transcript")
        return None

    except Exception as e:
        log(f"ERROR in extract_latest_assistant_message: {e}")
        return None

def clean_text_for_speech(text):
    """音声読み上げ用にテキストをクリーンアップ"""
    log(f"Cleaning text, original length: {len(text)}")

    text = re.sub(r'```[\s\S]*?```', '[コードブロック]', text)
    text = re.sub(r'`([^`]+)`', r'\1', text)
    text = re.sub(r'\[([^\]]+)\]\([^\)]+\)', r'\1', text)
    text = re.sub(r'^#+\s+', '', text, flags=re.MULTILINE)
    text = re.sub(r'\*\*([^\*]+)\*\*', r'\1', text)
    text = re.sub(r'\*([^\*]+)\*', r'\1', text)

    if len(text) > 500:
        text = text[:500] + "... 以下省略"
        log("Text truncated to 500 chars")

    result = text.strip()
    log(f"Cleaned text length: {len(result)}")
    log(f"Cleaned text: {result[:200]}")
    return result

def is_voicevox_available():
    """VOICEVOXが利用可能かチェック"""
    try:
        log("Checking VOICEVOX availability...")
        response = requests.get("http://127.0.0.1:50021/speakers", timeout=1)
        available = response.status_code == 200
        log(f"VOICEVOX available: {available}")
        return available
    except Exception as e:
        log(f"VOICEVOX not available: {e}")
        return False

def speak_with_voicevox(text, speaker_id=3, speed_scale=1.0):
    """VOICEVOXで音声を読み上げ"""
    try:
        log(f"Speaking with VOICEVOX, speaker={speaker_id}, speed={speed_scale}")
        base_url = "http://127.0.0.1:50021"

        log("Creating audio query...")
        query_response = requests.post(
            f"{base_url}/audio_query",
            params={"text": text, "speaker": speaker_id},
            timeout=10
        )
        query_response.raise_for_status()
        query_data = query_response.json()
        query_data["speedScale"] = speed_scale

        log("Synthesizing audio...")
        synthesis_response = requests.post(
            f"{base_url}/synthesis",
            params={"speaker": speaker_id},
            data=json.dumps(query_data),
            headers={"Content-Type": "application/json"},
            timeout=30
        )
        synthesis_response.raise_for_status()

        log(f"Audio data size: {len(synthesis_response.content)} bytes")

        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
            temp_path = f.name
            f.write(synthesis_response.content)
            log(f"Saved audio to: {temp_path}")

        try:
            log("Playing audio with afplay...")
            result = subprocess.run(["afplay", temp_path], check=True, capture_output=True, text=True)
            log(f"afplay completed successfully")
            return True
        except subprocess.CalledProcessError as e:
            log(f"afplay error: {e}, stdout: {e.stdout}, stderr: {e.stderr}")
            return False
        finally:
            Path(temp_path).unlink(missing_ok=True)
            log("Cleaned up temp file")

    except Exception as e:
        log(f"ERROR in speak_with_voicevox: {e}")
        return False

def main():
    try:
        log("="*60)
        log("Stop hook started")

        input_data = json.loads(sys.stdin.read())
        log(f"Input data: {json.dumps(input_data, indent=2)}")

        transcript_path = input_data.get('transcript_path')
        if not transcript_path:
            log("ERROR: No transcript_path in input")
            sys.exit(0)

        message = extract_latest_assistant_message(transcript_path)

        if message:
            clean_message = clean_text_for_speech(message)

            if clean_message:
                if is_voicevox_available():
                    speaker_id = int(os.environ.get('CLAUDE_VOICEVOX_SPEAKER', '3'))
                    speed_scale = float(os.environ.get('CLAUDE_VOICEVOX_SPEED', '1.0'))

                    success = speak_with_voicevox(clean_message, speaker_id, speed_scale)
                    log(f"Speech completed: {success}")
                else:
                    log("VOICEVOX not available, skipping")
            else:
                log("Clean message is empty")
        else:
            log("No message extracted from transcript")

        log("Stop hook completed")
        sys.exit(0)

    except Exception as e:
        log(f"FATAL ERROR: {e}")
        import traceback
        log(traceback.format_exc())
        sys.exit(0)

if __name__ == "__main__":
    main()
