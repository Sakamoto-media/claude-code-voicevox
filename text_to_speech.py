#!/usr/bin/env python3
"""
Claude Codeの出力を音声で読み上げるスクリプト
"""

import subprocess
import sys
import argparse

def speak_text(text, voice="Kyoko", rate=200):
    """
    テキストを音声で読み上げる

    Args:
        text: 読み上げるテキスト
        voice: 使用する音声（デフォルト: Kyoko）
        rate: 読み上げ速度（デフォルト: 200）
    """
    try:
        # sayコマンドを実行
        cmd = ["say", "-v", voice, "-r", str(rate), text]
        subprocess.run(cmd, check=True)
        return True
    except subprocess.CalledProcessError as e:
        print(f"エラー: 音声読み上げに失敗しました: {e}", file=sys.stderr)
        return False
    except Exception as e:
        print(f"予期しないエラー: {e}", file=sys.stderr)
        return False

def main():
    parser = argparse.ArgumentParser(
        description="テキストを音声で読み上げます"
    )
    parser.add_argument(
        "text",
        nargs="?",
        help="読み上げるテキスト（省略した場合は標準入力から読み込み）"
    )
    parser.add_argument(
        "-v", "--voice",
        default="Kyoko",
        help="使用する音声（デフォルト: Kyoko）"
    )
    parser.add_argument(
        "-r", "--rate",
        type=int,
        default=200,
        help="読み上げ速度（デフォルト: 200）"
    )

    args = parser.parse_args()

    # テキストの取得
    if args.text:
        text = args.text
    else:
        # 標準入力から読み込み
        text = sys.stdin.read()

    if not text.strip():
        print("エラー: 読み上げるテキストが空です", file=sys.stderr)
        sys.exit(1)

    # 音声読み上げ
    success = speak_text(text, args.voice, args.rate)
    sys.exit(0 if success else 1)

if __name__ == "__main__":
    main()
