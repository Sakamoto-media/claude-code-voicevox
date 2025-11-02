#!/usr/bin/env python3
"""
様々な音声オプションをテストするスクリプト
"""

import subprocess
import sys

def test_voice(voice_name, text="これはテストです。音声の品質を確認しています。"):
    """指定された音声でテストを実行"""
    print(f"\n{'='*60}")
    print(f"音声: {voice_name}")
    print(f"{'='*60}")
    try:
        subprocess.run(["say", "-v", voice_name, text], check=True)
        return True
    except Exception as e:
        print(f"エラー: {e}")
        return False

def main():
    test_text = "こんにちは。私はクロードです。このテキストを読み上げています。句読点や、区切りの自然さを確認してください。"

    print("日本語音声のテストを開始します...")
    print("各音声が順番に再生されます。\n")

    # macOS標準の日本語音声
    japanese_voices = [
        "Kyoko",
        "Eddy (日本語（日本）)",
        "Flo (日本語（日本）)",
        "Grandma (日本語（日本）)",
        "Grandpa (日本語（日本）)",
        "Reed (日本語（日本）)",
        "Rocko (日本語（日本）)",
        "Sandy (日本語（日本）)",
        "Shelley (日本語（日本）)"
    ]

    import time

    for i, voice in enumerate(japanese_voices, 1):
        print(f"\n[{i}/{len(japanese_voices)}] ", end="")
        test_voice(voice, test_text)
        if i < len(japanese_voices):
            print("2秒後に次の音声を再生します...")
            time.sleep(2)

if __name__ == "__main__":
    main()
