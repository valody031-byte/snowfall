# SNOWATMOSFER Windows Presence Agent
# Reads Windows' current media session and an allowlist of game processes.
import asyncio, json, threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

HOST, PORT = "127.0.0.1", 8765
ALLOWED_ORIGIN = "https://valody031-byte.github.io"
state = {"media": None, "game": None}
APP_NAMES = {"yandex":"Яндекс Музыка","spotify":"Spotify","apple":"Apple Music","soundcloud":"SoundCloud","chrome":"YouTube / браузер","msedge":"YouTube / браузер","firefox":"YouTube / браузер","browser":"Музыка в браузере"}
GAME_NAMES = {"cs2.exe":"Counter-Strike 2","dota2.exe":"Dota 2","minecraft.exe":"Minecraft","javaw.exe":"Minecraft","robloxplayerbeta.exe":"Roblox","fortniteclient-win64-shipping.exe":"Fortnite","valorant-win64-shipping.exe":"VALORANT","gta5.exe":"GTA V","eldenring.exe":"Elden Ring","r5apex.exe":"Apex Legends"}

def app_label(app_id):
    value=(app_id or "").lower()
    for key,label in APP_NAMES.items():
        if key in value: return label
    return (app_id or "Windows media").split("!")[0][:60]

async def read_media():
    try:
        from winsdk.windows.media.control import GlobalSystemMediaTransportControlsSessionManager as Manager, GlobalSystemMediaTransportControlsSessionPlaybackStatus as PlaybackStatus
        manager=await Manager.request_async()
        for session in manager.get_sessions():
            if session.get_playback_info().playback_status != PlaybackStatus.PLAYING: continue
            props=await session.try_get_media_properties_async()
            title=(props.title or "").strip()
            if title:
                app_id=session.source_app_user_model_id
                return {"playing":True,"provider":app_label(app_id),"app":app_id,"title":title[:180],"artist":(props.artist or "")[:180],"url":None}
    except Exception: return None
    return None

def read_game():
    try:
        import psutil
        names={(p.info.get("name") or "").lower() for p in psutil.process_iter(["name"])}
        for name,label in GAME_NAMES.items():
            if name in names: return label
        if "steam.exe" in names: return "Steam открыт"
        if "discord.exe" in names: return "Discord открыт"
    except Exception: pass
    return None

async def monitor():
    while True:
        media=await read_media()
        state["media"]=media
        state["game"]=None if media else read_game()
        await asyncio.sleep(5)

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path!="/status": self.send_error(404); return
        body=json.dumps(state,ensure_ascii=False).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type","application/json; charset=utf-8")
        self.send_header("Content-Length",str(len(body)))
        self.send_header("Cache-Control","no-store")
        self.send_header("Access-Control-Allow-Origin",ALLOWED_ORIGIN)
        self.end_headers(); self.wfile.write(body)
    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin",ALLOWED_ORIGIN)
        self.send_header("Access-Control-Allow-Methods","GET, OPTIONS")
        self.send_header("Access-Control-Allow-Headers","Content-Type")
        self.end_headers()
    def log_message(self,*_): pass

if __name__=="__main__":
    threading.Thread(target=lambda: asyncio.run(monitor()),daemon=True).start()
    print("SNOWATMOSFER Presence Agent: http://127.0.0.1:8765/status")
    print("Keep this window open while using the messenger. Ctrl+C to stop.")
    ThreadingHTTPServer((HOST,PORT),Handler).serve_forever()
