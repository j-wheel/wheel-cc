from flask import Flask, Response, request, jsonify
import asyncio
import os
import yt_dlp
from downloader import download_and_convert, PROCESSED_DIR, DOWNLOAD_DIR
import traceback
from flask import send_from_directory
from werkzeug.utils import secure_filename

app = Flask(__name__)
streamed_files = set()

SETUP_DIR = os.path.join(os.path.dirname(__file__), "setup_files")

@app.before_request
def check_auth_headers():
    if request.headers.get("X-API-Key") != "CrackInc4Ever":
        return jsonify({"status": "error", "detail": "Unauthorized"}), 403

@app.route('/setup/<path:filename>')
def setup_files(filename):
    try:
        safe_path = os.path.normpath(filename)
        if ".." in safe_path or safe_path.startswith("/"):
            return jsonify({"status": "error", "detail": "Invalid path"}), 400

        file_path = os.path.join(SETUP_DIR, safe_path)

        if not os.path.realpath(file_path).startswith(os.path.realpath(SETUP_DIR)):
            return jsonify({"status": "error", "detail": "Invalid path"}), 400

        return send_from_directory(SETUP_DIR, safe_path)
    except Exception as e:
        traceback.print_exc()
        return jsonify({"status": "error", "detail": str(e)}), 404

@app.route('/download', methods=['POST'])
async def fetch_and_convert():
    try:
        data = request.get_json(force=True)
        url = data.get("url")
        name = data.get("name")
        sample_rate = data.get("sample_rate", 48000)

        if not url or not name:
            return jsonify({"error": "Missing 'url' or 'name'"}), 400

        dfpwm_path = os.path.join(PROCESSED_DIR, f"{name}.dfpwm")
        if os.path.exists(dfpwm_path):
            streamed_files.add(name)
            return jsonify({
                "status": "already processed",
                "file": f"{name}.dfpwm",
                "title": name
            }), 200

        result = await download_and_convert(url, name, sample_rate)
        return jsonify({
            "status": "success",
            "file": f"{name}.dfpwm",
            "title": result.get("title", name)
        })

    except Exception as e:
        traceback.print_exc()
        return jsonify({
            "status": "error",
            "detail": str(e)
        }), 500

@app.route('/search', methods=['POST'])
def search_youtube():
    try:
        data = request.get_json(force=True)
        if not data or 'query' not in data:
            return jsonify({"status": "error", "detail": "Missing query"}), 400

        query = data.get("query")
        max_results = data.get("max_results", 5)

        ydl_opts = {
            'quiet': True,
            'no_warnings': True,
            'extract_flat': True,
            'force_generic_extractor': False
        }

        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(f"ytsearch{max_results}:{query}", download=False)

            results = []
            for entry in info.get('entries', []):
                results.append({
                    'title': entry.get('title', 'Unknown'),
                    'url': entry.get('url', ''),
                    'duration': format_duration(entry.get('duration', 0)),
                    'views': format_views(entry.get('view_count', 0)),
                    'uploader': entry.get('uploader', 'Unknown')
                })

            return jsonify({"status": "success", "results": results})
    except Exception as e:
        traceback.print_exc()
        return jsonify({"status": "error", "detail": str(e)}), 500

def format_duration(seconds):
    if not seconds:
        return "??:??"

    minutes, seconds = divmod(int(seconds), 60)
    hours, minutes = divmod(minutes, 60)

    if hours > 0:
        return f"{hours}:{minutes:02d}:{seconds:02d}"
    else:
        return f"{minutes}:{seconds:02d}"

def format_views(views):
    if not views:
        return "? views"

    if views >= 1000000:
        return f"{views/1000000:.1f}M views"
    elif views >= 1000:
        return f"{views/1000:.1f}K views"
    else:
        return f"{views} views"

@app.route('/stream/<filename>')
def stream_file(filename):
    safe_name = secure_filename(filename)
    file_path = os.path.join(PROCESSED_DIR, safe_name)

    if not os.path.realpath(file_path).startswith(os.path.realpath(PROCESSED_DIR)):
        return "Invalid path", 400

    if not os.path.exists(file_path):
        return "File not found", 404

    name = os.path.splitext(safe_name)[0]

    def generate():
        try:
            with open(file_path, "rb") as f:
                while True:
                    chunk = f.read(512)
                    if not chunk:
                        break
                    yield chunk
        finally:
            streamed_files.add(name)
            cleanup_files(name)

    return Response(generate(), mimetype='application/octet-stream')

def cleanup_files(name):
    for file in os.listdir(DOWNLOAD_DIR):
        if name in file:
            try:
                os.remove(os.path.join(DOWNLOAD_DIR, file))
            except:
                pass
    dfpwm_path = os.path.join(PROCESSED_DIR, f"{name}.dfpwm")
    if os.path.exists(dfpwm_path):
        try:
            os.remove(dfpwm_path)
        except:
            pass

if __name__ == '__main__':
    app.run(host='127.0.0.1', port=)
