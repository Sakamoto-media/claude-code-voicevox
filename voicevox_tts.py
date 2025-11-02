#!/usr/bin/env python3
"""
VOICEVOX APIを使用した音声合成スクリプト
"""

import requests
import json
import sys
import argparse
import subprocess
import tempfile
from pathlib import Path

class VoicevoxTTS:
    def __init__(self, host="127.0.0.1", port=50021):
        self.base_url = f"http://{host}:{port}"

    def is_available(self):
        """VOICEVOXが利用可能かチェック"""
        try:
            response = requests.get(f"{self.base_url}/speakers", timeout=2)
            return response.status_code == 200
        except:
            return False

    def get_speakers(self):
        """利用可能なスピーカー一覧を取得"""
        try:
            response = requests.get(f"{self.base_url}/speakers")
            response.raise_for_status()
            return response.json()
        except Exception as e:
            print(f"スピーカー一覧の取得に失敗: {e}", file=sys.stderr)
            return []

    def synthesize(self, text, speaker_id=3, speed_scale=1.0):
        """
        テキストを音声合成

        Args:
            text: 合成するテキスト
            speaker_id: スピーカーID（デフォルト: 3 = ずんだもん（ノーマル））
            speed_scale: 話速（デフォルト: 1.0）

        Returns:
            音声データ（WAV形式のバイト列）
        """
        try:
            # 音声合成用のクエリを作成
            query_response = requests.post(
                f"{self.base_url}/audio_query",
                params={"text": text, "speaker": speaker_id},
                timeout=10
            )
            query_response.raise_for_status()
            query_data = query_response.json()

            # 話速を調整
            query_data["speedScale"] = speed_scale

            # 音声合成を実行
            synthesis_response = requests.post(
                f"{self.base_url}/synthesis",
                params={"speaker": speaker_id},
                data=json.dumps(query_data),
                headers={"Content-Type": "application/json"},
                timeout=120
            )
            synthesis_response.raise_for_status()

            return synthesis_response.content

        except Exception as e:
            print(f"音声合成エラー: {e}", file=sys.stderr)
            return None

    def speak(self, text, speaker_id=3, speed_scale=1.0):
        """
        テキストを音声で読み上げ

        Args:
            text: 読み上げるテキスト
            speaker_id: スピーカーID
            speed_scale: 話速
        """
        audio_data = self.synthesize(text, speaker_id, speed_scale)
        if not audio_data:
            return False

        # 一時ファイルに保存して再生
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
            temp_path = f.name
            f.write(audio_data)

        try:
            # macOSのafplayコマンドで再生
            subprocess.run(["afplay", temp_path], check=True)
            return True
        except Exception as e:
            print(f"音声再生エラー: {e}", file=sys.stderr)
            return False
        finally:
            # 一時ファイルを削除
            Path(temp_path).unlink(missing_ok=True)


def list_speakers():
    """スピーカー一覧を表示"""
    tts = VoicevoxTTS()

    if not tts.is_available():
        print("エラー: VOICEVOXに接続できません", file=sys.stderr)
        print("VOICEVOXが起動しているか確認してください", file=sys.stderr)
        return False

    speakers = tts.get_speakers()

    print("利用可能なVOICEVOXスピーカー:")
    print("=" * 60)

    for speaker in speakers:
        print(f"\n【{speaker['name']}】")
        for style in speaker['styles']:
            print(f"  ID: {style['id']:3d} - {style['name']}")

    return True


def main():
    parser = argparse.ArgumentParser(
        description="VOICEVOXを使用した音声合成"
    )
    parser.add_argument(
        "text",
        nargs="?",
        help="読み上げるテキスト（省略時は標準入力）"
    )
    parser.add_argument(
        "-s", "--speaker",
        type=int,
        default=3,
        help="スピーカーID（デフォルト: 3 = ずんだもん）"
    )
    parser.add_argument(
        "-r", "--rate",
        type=float,
        default=1.0,
        help="話速（デフォルト: 1.0）"
    )
    parser.add_argument(
        "-l", "--list",
        action="store_true",
        help="利用可能なスピーカー一覧を表示"
    )

    args = parser.parse_args()

    # スピーカー一覧表示
    if args.list:
        sys.exit(0 if list_speakers() else 1)

    # テキスト取得
    if args.text:
        text = args.text
    else:
        text = sys.stdin.read()

    if not text.strip():
        print("エラー: 読み上げるテキストが空です", file=sys.stderr)
        sys.exit(1)

    # 音声合成・再生
    tts = VoicevoxTTS()

    if not tts.is_available():
        print("エラー: VOICEVOXに接続できません", file=sys.stderr)
        print("VOICEVOXが起動しているか確認してください", file=sys.stderr)
        sys.exit(1)

    success = tts.speak(text, args.speaker, args.rate)
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
