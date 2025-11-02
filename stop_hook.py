#!/usr/bin/env python3
"""
Claude Code Stop Hook: 応答を音声で読み上げる
このフックはClaude Codeが応答を終えた時に実行され、
最新の応答を音声で読み上げます。
"""

import json
import sys
import subprocess
import os
from pathlib import Path
import re
import requests
import tempfile

def extract_latest_assistant_message(transcript_path):
    """
    トランスクリプトファイルから最新のアシスタント応答を抽出

    Args:
        transcript_path: トランスクリプトファイルのパス

    Returns:
        最新のアシスタント応答テキスト（なければNone）
    """
    try:
        transcript_path = Path(transcript_path).expanduser()
        if not transcript_path.exists():
            print(f"トランスクリプトファイルが見つかりません: {transcript_path}", file=sys.stderr)
            return None

        # トランスクリプトファイルを読み込み（JSONL形式）
        with open(transcript_path, 'r', encoding='utf-8') as f:
            lines = f.readlines()

        # 最後から順に検索して、最新のアシスタントメッセージを探す
        for line in reversed(lines):
            try:
                entry = json.loads(line.strip())
                if entry.get('role') == 'assistant':
                    # contentフィールドからテキストを抽出
                    content = entry.get('content', [])
                    if isinstance(content, list):
                        # テキストブロックのみを抽出
                        text_parts = []
                        for block in content:
                            if isinstance(block, dict) and block.get('type') == 'text':
                                text_parts.append(block.get('text', ''))
                        if text_parts:
                            return '\n'.join(text_parts)
                    elif isinstance(content, str):
                        return content
            except json.JSONDecodeError:
                continue

        return None

    except Exception as e:
        print(f"トランスクリプト読み込みエラー: {e}", file=sys.stderr)
        return None

def clean_text_for_speech(text):
    """
    音声読み上げ用にテキストをクリーンアップ

    Args:
        text: 元のテキスト

    Returns:
        クリーンアップされたテキスト
    """
    # マークダウンのコードブロックを削除
    text = re.sub(r'```[\s\S]*?```', '[コードブロック]', text)

    # インラインコードを簡略化
    text = re.sub(r'`([^`]+)`', r'\1', text)

    # マークダウンのリンクを簡略化
    text = re.sub(r'\[([^\]]+)\]\([^\)]+\)', r'\1', text)

    # マークダウンの見出し記号を削除
    text = re.sub(r'^#+\s+', '', text, flags=re.MULTILINE)

    # マークダウンの太字・イタリックを削除
    text = re.sub(r'\*\*([^\*]+)\*\*', r'\1', text)
    text = re.sub(r'\*([^\*]+)\*', r'\1', text)

    # 長すぎるテキストは要約（最初の500文字程度）
    if len(text) > 500:
        text = text[:500] + "... 以下省略"

    return text.strip()

def is_voicevox_available(host="127.0.0.1", port=50021):
    """VOICEVOXが利用可能かチェック"""
    try:
        response = requests.get(f"http://{host}:{port}/speakers", timeout=1)
        return response.status_code == 200
    except:
        return False

def speak_with_voicevox(text, speaker_id=3, speed_scale=1.0):
    """
    VOICEVOXで音声を読み上げ

    Args:
        text: 読み上げるテキスト
        speaker_id: スピーカーID（デフォルト: 3 = ずんだもん）
        speed_scale: 話速
    """
    try:
        base_url = "http://127.0.0.1:50021"

        # 音声合成用のクエリを作成
        query_response = requests.post(
            f"{base_url}/audio_query",
            params={"text": text, "speaker": speaker_id},
            timeout=10
        )
        query_response.raise_for_status()
        query_data = query_response.json()

        # 話速を調整
        query_data["speedScale"] = speed_scale

        # 音声合成を実行
        synthesis_response = requests.post(
            f"{base_url}/synthesis",
            params={"speaker": speaker_id},
            data=json.dumps(query_data),
            headers={"Content-Type": "application/json"},
            timeout=30
        )
        synthesis_response.raise_for_status()

        # 一時ファイルに保存して再生
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
            temp_path = f.name
            f.write(synthesis_response.content)

        try:
            subprocess.run(["afplay", temp_path], check=True, stderr=subprocess.DEVNULL)
        finally:
            Path(temp_path).unlink(missing_ok=True)

        return True

    except Exception as e:
        print(f"VOICEVOX音声読み上げエラー: {e}", file=sys.stderr)
        return False

def speak_with_say(text, voice="Kyoko", rate=200):
    """
    macOSのsayコマンドで音声を読み上げ

    Args:
        text: 読み上げるテキスト
        voice: 使用する音声
        rate: 読み上げ速度
    """
    try:
        cmd = ["say", "-v", voice, "-r", str(rate), text]
        subprocess.run(cmd, check=True, stderr=subprocess.DEVNULL)
        return True
    except Exception as e:
        print(f"Say音声読み上げエラー: {e}", file=sys.stderr)
        return False

def speak_text(text):
    """
    テキストを音声で読み上げ（VOICEVOXを優先、なければsayコマンド）

    Args:
        text: 読み上げるテキスト
    """
    # 環境変数から設定を取得
    use_voicevox = os.environ.get('CLAUDE_USE_VOICEVOX', 'auto')

    # VOICEVOXを使用
    if use_voicevox in ['auto', 'yes', 'true', '1']:
        if is_voicevox_available():
            speaker_id = int(os.environ.get('CLAUDE_VOICEVOX_SPEAKER', '3'))
            speed_scale = float(os.environ.get('CLAUDE_VOICEVOX_SPEED', '1.0'))

            if speak_with_voicevox(text, speaker_id, speed_scale):
                return

    # VOICEVOXが使えない場合、またはuse_voicevox='no'の場合はsayコマンドを使用
    voice = os.environ.get('CLAUDE_VOICE', 'Kyoko')
    rate = int(os.environ.get('CLAUDE_VOICE_RATE', '200'))
    speak_with_say(text, voice, rate)

def main():
    try:
        # stdinからJSONを読み取り
        input_data = json.loads(sys.stdin.read())

        # transcript_pathを取得
        transcript_path = input_data.get('transcript_path')
        if not transcript_path:
            print("transcript_pathが見つかりません", file=sys.stderr)
            sys.exit(0)

        # 最新のアシスタントメッセージを抽出
        message = extract_latest_assistant_message(transcript_path)

        if message:
            # テキストをクリーンアップ
            clean_message = clean_text_for_speech(message)

            if clean_message:
                # 音声で読み上げ（VOICEVOXを優先、なければsay）
                speak_text(clean_message)

        # 正常終了（exit code 0）
        sys.exit(0)

    except Exception as e:
        print(f"Stop hook エラー: {e}", file=sys.stderr)
        sys.exit(0)  # エラーでもClaude Codeの動作を妨げないように0で終了

if __name__ == "__main__":
    main()
