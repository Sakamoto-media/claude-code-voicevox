#!/bin/bash
# VOICEVOXのインストールと起動を支援するスクリプト

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=========================================="
echo "VOICEVOX セットアップスクリプト"
echo "=========================================="
echo ""

# VOICEVOXが既に起動しているかチェック
check_voicevox() {
    if curl -s http://localhost:50021/speakers > /dev/null 2>&1; then
        echo "✓ VOICEVOXは既に起動しています"
        return 0
    else
        return 1
    fi
}

# Docker版のVOICEVOXを起動
start_docker_voicevox() {
    echo "Docker版VOICEVOXを起動しています..."

    # Dockerが起動しているかチェック
    if ! docker info > /dev/null 2>&1; then
        echo "エラー: Dockerデーモンが起動していません"
        echo "Docker Desktopを起動してから、再度このスクリプトを実行してください"
        return 1
    fi

    # 既存のコンテナをチェック
    if docker ps -a --format '{{.Names}}' | grep -q '^voicevox_engine$'; then
        echo "既存のVOICEVOXコンテナを起動しています..."
        docker start voicevox_engine
    else
        echo "新しいVOICEVOXコンテナを作成しています..."
        docker run -d -p 50021:50021 \
            --name voicevox_engine \
            voicevox/voicevox_engine:cpu-ubuntu20.04-latest
    fi

    # 起動を待機
    echo "VOICEVOXの起動を待っています..."
    for i in {1..30}; do
        if check_voicevox; then
            echo "✓ VOICEVOXが正常に起動しました"
            return 0
        fi
        sleep 1
    done

    echo "エラー: VOICEVOXの起動がタイムアウトしました"
    return 1
}

# メインメニュー
main() {
    echo "VOICEVOXのセットアップ方法を選択してください:"
    echo ""
    echo "1) VOICEVOXが既に起動しているかチェック"
    echo "2) Docker版VOICEVOXを起動（Docker Desktop起動済みの場合）"
    echo "3) VOICEVOX GUIアプリのダウンロードページを開く"
    echo "4) VOICEVOXのテストを実行"
    echo "5) 利用可能なスピーカー一覧を表示"
    echo "0) 終了"
    echo ""

    read -p "選択してください [0-5]: " choice

    case $choice in
        1)
            if check_voicevox; then
                echo ""
                echo "VOICEVOXは正常に動作しています"
                echo "voicevox_tts.pyで音声合成を試してみてください"
            else
                echo ""
                echo "VOICEVOXが起動していません"
                echo "オプション2または3を選択してVOICEVOXを起動してください"
            fi
            ;;
        2)
            start_docker_voicevox
            ;;
        3)
            echo "VOICEVOXのダウンロードページをブラウザで開きます..."
            open "https://voicevox.hiroshiba.jp/"
            echo ""
            echo "ダウンロード・インストール後、VOICEVOXアプリを起動してください"
            echo "起動すると、自動的にAPIサーバー(http://localhost:50021)が起動します"
            ;;
        4)
            if check_voicevox; then
                echo ""
                echo "テストを実行します..."
                "$SCRIPT_DIR/voicevox_tts.py" "これはVOICEVOXのテストです。正常に動作しています。"
            else
                echo ""
                echo "エラー: VOICEVOXが起動していません"
            fi
            ;;
        5)
            if check_voicevox; then
                "$SCRIPT_DIR/voicevox_tts.py" --list
            else
                echo ""
                echo "エラー: VOICEVOXが起動していません"
            fi
            ;;
        0)
            echo "終了します"
            exit 0
            ;;
        *)
            echo "無効な選択です"
            exit 1
            ;;
    esac
}

main
