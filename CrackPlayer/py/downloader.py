import asyncio
import yt_dlp
import os
import subprocess
import uuid
from concurrent.futures import ThreadPoolExecutor
import re
import datetime
import traceback

DOWNLOAD_DIR = "download"
PROCESSED_DIR = "processed"
DEBUG_LOG = "debug.log"
MAX_FILES = 1

os.makedirs(DOWNLOAD_DIR, exist_ok=True)
os.makedirs(PROCESSED_DIR, exist_ok=True)

executor = ThreadPoolExecutor(max_workers=4)

def log_debug(message):
    timestamp = datetime.datetime.now().strftime("[%Y-%m-%d %H:%M:%S]")
    with open(DEBUG_LOG, "a", encoding="utf-8") as f:
        f.write(f"{timestamp} {message}\n")

def ffmpeg_convert(input_path, output_path, sample_rate=96000):
    cmd = [
        "ffmpeg", "-y",
        "-i", input_path,
        "-ac", "1",
        "-ar", str(sample_rate),
        "-af",
        "pan=mono|c0=0.5*c0+0.5*c1," +
        "highpass=f=60," +
        "lowpass=f=15000," +
        "afftdn=nf=-40," +
        "asoftclip=type=tanh," +
        "equalizer=f=80:t=h:width=100:g=-5," +
        "equalizer=f=150:t=h:width_type=h:width=200:g=-3," +
        "equalizer=f=3500:t=q:width_type=h:width=1000:g=2," +
        "alimiter=limit=0.95," +
        "loudnorm=I=-16:TP=-3:LRA=8," +
        "dynaudnorm=f=150:g=3:p=0.7:m=15:s=25," +
        "alimiter=limit=0.90," +
        "aresample=resampler=soxr:osf=s32:precision=33:dither_method=triangular",
        "-f", "dfpwm",
        output_path
    ]

    log_debug(f"Running ffmpeg DFPWM conversion with sample rate {sample_rate}:\n{' '.join(cmd)}")
    result = subprocess.run(cmd, capture_output=True, text=True)
    log_debug("FFmpeg stdout:\n" + result.stdout)
    log_debug("FFmpeg stderr:\n" + result.stderr)

def is_url(text):
    return re.match(r'^https?://', text) is not None

def cleanup_old_files(directory, max_files):
    files = sorted(
        ((os.path.join(directory, f), os.path.getmtime(os.path.join(directory, f))) for f in os.listdir(directory)),
        key=lambda x: x[1]
    )
    for path, _ in files[:-max_files]:
        try:
            os.remove(path)
        except:
            pass

async def download_and_convert(query: str, name: str, sample_rate=48000):
    unique_id = f"{name}_{uuid.uuid4().hex}"
    base_path = os.path.join(DOWNLOAD_DIR, unique_id)
    wav_path = base_path + ".wav"
    temp_dfpwm_path = os.path.join(PROCESSED_DIR, f"{unique_id}.dfpwm")
    final_dfpwm_path = os.path.join(PROCESSED_DIR, f"{name}.dfpwm")

    if not is_url(query):
        query = f"ytsearch:{query}"

    result_info = {}

    ydl_opts = {
        'format': 'bestaudio/best',
        'outtmpl': base_path + ".%(ext)s",
        'noplaylist': True,
        'quiet': True,
        'no_warnings': True,
    }

    log_debug(f"Starting download: {query} (sample rate: {sample_rate}) by request name: {name}")
    loop = asyncio.get_event_loop()

    def run_yt():
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(query, download=True)
            return info

    info_dict = await loop.run_in_executor(executor, run_yt)

    title = info_dict.get("title", "Unknown Title")
    result_info["title"] = title
    log_debug(f"Extracted Title: {title}")

    downloaded_file = None
    for file in os.listdir(DOWNLOAD_DIR):
        if file.startswith(unique_id) and not file.endswith(".wav"):
            downloaded_file = os.path.join(DOWNLOAD_DIR, file)
            break

    if not downloaded_file:
        log_debug("Download failed: no audio file found.")
        raise Exception("Failed to find downloaded audio file.")

    def convert_to_wav():
        cmd = [
            "ffmpeg", "-y",
            "-i", downloaded_file,
            "-ac", "2",
            "-ar", str(sample_rate),
            wav_path
        ]
        log_debug(f"Running ffmpeg WAV conversion with sample rate {sample_rate}:\n{' '.join(cmd)}")
        result = subprocess.run(cmd, capture_output=True, text=True)
        log_debug("FFmpeg WAV stdout:\n" + result.stdout)
        log_debug("FFmpeg WAV stderr:\n" + result.stderr)

    await loop.run_in_executor(executor, convert_to_wav)

    def process_ffmpeg():
        ffmpeg_convert(wav_path, temp_dfpwm_path, sample_rate)

    await loop.run_in_executor(executor, process_ffmpeg)

    if os.path.exists(wav_path):
        os.remove(wav_path)
        log_debug(f"Removed intermediate WAV: {wav_path}")

    os.rename(temp_dfpwm_path, final_dfpwm_path)
    log_debug(f"Renamed {temp_dfpwm_path} to {final_dfpwm_path}")

    cleanup_old_files(DOWNLOAD_DIR, MAX_FILES)
    cleanup_old_files(PROCESSED_DIR, MAX_FILES)

    log_debug(f"Finished conversion: {final_dfpwm_path}")
    result_info["dfpwm_path"] = final_dfpwm_path
    return result_info
