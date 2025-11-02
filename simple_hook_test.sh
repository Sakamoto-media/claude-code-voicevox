#!/bin/bash
# Claude Code Stop Hook - VOICEVOX音声読み上げ

LOG_FILE="/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/hook_debug2.log"

echo "=== Hook started at $(date) ===" >> "$LOG_FILE"

# pyenvのPythonを使用
export PATH="/Users/sakamotoryouken/.pyenv/shims:$PATH"

# stdinからJSONを読み取る
INPUT=$(cat)
echo "INPUT received: ${INPUT:0:200}" >> "$LOG_FILE"

# transcript_pathを抽出
TRANSCRIPT_PATH=$(echo "$INPUT" | python3 -c "import sys, json; data=json.load(sys.stdin); print(data.get('transcript_path', ''))" 2>>"$LOG_FILE")
echo "TRANSCRIPT_PATH: $TRANSCRIPT_PATH" >> "$LOG_FILE"

if [ -z "$TRANSCRIPT_PATH" ]; then
    echo "ERROR: No transcript path" >> "$LOG_FILE"
    exit 0
fi

# 最新のアシスタントメッセージを抽出して音声読み上げ
python3 - "$TRANSCRIPT_PATH" << 'PYTHON_EOF'
import json
import sys
import subprocess
import re
import threading
import queue
import time
import requests
import tempfile
from pathlib import Path

log_file = "/Users/sakamotoryouken/Desktop/MCP/会話/音声出力/hook_debug2.log"

def log(msg):
    with open(log_file, 'a') as f:
        f.write(msg + '\n')

def extract_latest_message(transcript_path):
    try:
        log(f"Reading transcript: {transcript_path}")
        with open(transcript_path, 'r') as f:
            lines = f.readlines()

        log(f"Transcript has {len(lines)} lines")

        for line in reversed(lines):
            try:
                entry = json.loads(line.strip())
                # Claude Codeのトランスクリプト形式に対応
                if entry.get('type') == 'assistant':
                    message = entry.get('message', {})
                    content = message.get('content', [])
                    if isinstance(content, list):
                        text_parts = []
                        for block in content:
                            if isinstance(block, dict) and block.get('type') == 'text':
                                text_parts.append(block.get('text', ''))
                        if text_parts:
                            msg = '\n'.join(text_parts)
                            log(f"Extracted message: {len(msg)} chars")
                            return msg
            except Exception as e:
                log(f"Error parsing line: {e}")
                continue
        log("No assistant message found")
        return None
    except Exception as e:
        log(f"Error extracting message: {e}")
        return None

def clean_text(text):
    # マークダウンのクリーンアップ
    # コードブロックを削除（複数行）
    text = re.sub(r'```[\s\S]*?```', '', text)

    # インラインコードのバッククォートを削除
    text = re.sub(r'`([^`]+)`', r'\1', text)

    # リンクを簡略化
    text = re.sub(r'\[([^\]]+)\]\([^\)]+\)', r'\1', text)

    # 見出し記号を削除
    text = re.sub(r'^#+\s+', '', text, flags=re.MULTILINE)

    # 太字を削除
    text = re.sub(r'\*\*([^\*]+)\*\*', r'\1', text)

    # イタリックを削除
    text = re.sub(r'\*([^\*]+)\*', r'\1', text)

    # リストマーカーを削除
    text = re.sub(r'^\s*[-\*]\s+', '', text, flags=re.MULTILINE)

    # 余分な空行を削除
    text = re.sub(r'\n\s*\n+', '\n', text)

    # 2000文字で切る
    if len(text) > 2000:
        text = text[:2000] + "。以下省略。"

    return text.strip()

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

def synthesize_audio(text, speaker_id=3, speed_scale=1.5):
    """VOICEVOXで音声合成（音声データを返す）"""
    try:
        base_url = "http://127.0.0.1:50021"
        start_time = time.time()

        # 音声合成用のクエリを作成
        query_start = time.time()
        query_response = requests.post(
            f"{base_url}/audio_query",
            params={"text": text, "speaker": speaker_id},
            timeout=10
        )
        query_response.raise_for_status()
        query_data = query_response.json()
        query_time = time.time() - query_start
        log(f"synthesize_audio: Query creation took {query_time:.2f}s")

        # 話速を調整
        query_data["speedScale"] = speed_scale

        # 音声合成を実行
        synthesis_start = time.time()
        synthesis_response = requests.post(
            f"{base_url}/synthesis",
            params={"speaker": speaker_id},
            json=query_data,
            timeout=60
        )
        synthesis_response.raise_for_status()
        synthesis_time = time.time() - synthesis_start

        total_time = time.time() - start_time
        log(f"synthesize_audio: Synthesis took {synthesis_time:.2f}s, total {total_time:.2f}s")

        return synthesis_response.content
    except Exception as e:
        log(f"Synthesis error: {e}")
        return None

def play_audio(audio_data):
    """音声データを再生"""
    if not audio_data:
        log("play_audio: No audio data")
        return False

    temp_path = None
    try:
        start_time = time.time()
        log(f"play_audio: Creating temp file for {len(audio_data)} bytes")

        file_start = time.time()
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as f:
            temp_path = f.name
            f.write(audio_data)
        file_time = time.time() - file_start
        log(f"play_audio: Temp file created at {temp_path} in {file_time:.2f}s")

        log(f"play_audio: Starting afplay...")
        afplay_start = time.time()
        result = subprocess.run(["afplay", temp_path], check=True, timeout=100)
        afplay_time = time.time() - afplay_start
        log(f"play_audio: afplay completed in {afplay_time:.2f}s with return code {result.returncode}")

        log(f"play_audio: Deleting temp file...")
        Path(temp_path).unlink(missing_ok=True)

        total_time = time.time() - start_time
        log(f"play_audio: Total playback time: {total_time:.2f}s")
        return True
    except subprocess.TimeoutExpired:
        elapsed = time.time() - start_time
        log(f"play_audio: afplay timeout after 100 seconds (elapsed: {elapsed:.2f}s)")
        if temp_path:
            Path(temp_path).unlink(missing_ok=True)
        return False
    except Exception as e:
        elapsed = time.time() - start_time
        log(f"play_audio: Error after {elapsed:.2f}s: {e}")
        import traceback
        log(f"play_audio: Traceback: {traceback.format_exc()}")
        if temp_path:
            Path(temp_path).unlink(missing_ok=True)
        return False

def speak_with_pipeline(text):
    """テキストを分割して、変換と再生を並列パイプライン処理"""
    pipeline_start = time.time()
    chunks = split_text_into_chunks(text, max_chars=300)
    log(f"Split into {len(chunks)} chunks")

    audio_queue = queue.Queue(maxsize=5)  # バッファサイズを増やす
    conversion_done = threading.Event()
    error_occurred = threading.Event()

    def convert_chunks():
        """音声変換スレッド（次々に変換してキューに入れる）"""
        try:
            for i, chunk in enumerate(chunks):
                if error_occurred.is_set():
                    log(f"Conversion stopped due to error at chunk {i+1}")
                    break

                chunk_start = time.time()
                log(f"Converting chunk {i+1}/{len(chunks)} ({len(chunk)} chars)...")
                try:
                    audio_data = synthesize_audio(chunk, speaker_id=3, speed_scale=1.5)

                    if audio_data:
                        chunk_time = time.time() - chunk_start
                        log(f"Chunk {i+1} converted successfully in {chunk_time:.2f}s, adding to queue...")
                        audio_queue.put(('success', i, audio_data), timeout=5)
                        log(f"Chunk {i+1} added to queue (queue size: {audio_queue.qsize()})")
                    else:
                        chunk_time = time.time() - chunk_start
                        log(f"Chunk {i+1} conversion returned None after {chunk_time:.2f}s")
                        audio_queue.put(('error', i, None), timeout=5)
                except queue.Full:
                    log(f"Queue full when adding chunk {i+1}, waiting...")
                    time.sleep(1)
                except Exception as e:
                    log(f"Error converting chunk {i+1}: {e}")
                    audio_queue.put(('error', i, None), timeout=5)
        except Exception as e:
            log(f"Conversion thread error: {e}")
            import traceback
            log(f"Traceback: {traceback.format_exc()}")
            error_occurred.set()
        finally:
            log(f"Conversion thread completed")
            conversion_done.set()

    def play_chunks():
        """音声再生スレッド（キューから取り出して順次再生）"""
        played = 0
        while played < len(chunks):
            try:
                log(f"Waiting for chunk {played+1} from queue (queue size: {audio_queue.qsize()})...")
                item = audio_queue.get(timeout=5)
                status, idx, audio_data = item
                log(f"Got chunk {idx+1} from queue (status: {status})")

                if status == 'error':
                    log(f"Chunk {idx+1} had conversion error, skipping")
                else:
                    log(f"Playing chunk {idx+1}/{len(chunks)}...")
                    try:
                        success = play_audio(audio_data)
                        if success:
                            log(f"Chunk {idx+1} played successfully")
                        else:
                            log(f"Chunk {idx+1} playback failed")
                    except Exception as e:
                        log(f"Error playing chunk {idx+1}: {e}")

                played += 1
            except queue.Empty:
                log(f"Queue empty after waiting (played: {played}/{len(chunks)}, conversion_done: {conversion_done.is_set()})")
                if conversion_done.is_set():
                    log(f"Conversion done and queue empty, breaking")
                    break
                continue
            except Exception as e:
                log(f"Playback thread error: {e}")
                import traceback
                log(f"Traceback: {traceback.format_exc()}")
                error_occurred.set()
                break

        log(f"Playback thread completed (played {played}/{len(chunks)} chunks)")

    # スレッド起動（変換と再生を並列実行）
    converter = threading.Thread(target=convert_chunks)
    player = threading.Thread(target=play_chunks)

    log("Starting converter and player threads...")
    converter.start()
    player.start()

    log("Waiting for threads to complete...")
    converter.join(timeout=600)  # 最大10分
    player.join(timeout=600)

    if converter.is_alive():
        log("WARNING: Converter thread still alive after timeout")
    if player.is_alive():
        log("WARNING: Player thread still alive after timeout")

    pipeline_time = time.time() - pipeline_start
    log(f"Threads completed - Total pipeline time: {pipeline_time:.2f}s")

transcript_path = sys.argv[1]
message = extract_latest_message(transcript_path)

if message:
    log(f"Message extracted successfully")
    clean_message = clean_text(message)
    log(f"Cleaned message: {len(clean_message)} chars")
    if clean_message:
        # VOICEVOXで読み上げ（パイプライン処理）
        log("Starting VOICEVOX playback with chunking...")
        try:
            speak_with_pipeline(clean_message)
            log("VOICEVOX playback completed")
        except Exception as e:
            log(f"Error in pipeline: {e}")
    else:
        log("Clean message is empty")
else:
    log("No message to read")
PYTHON_EOF

echo "=== Hook completed at $(date) ===" >> "$LOG_FILE"

exit 0
