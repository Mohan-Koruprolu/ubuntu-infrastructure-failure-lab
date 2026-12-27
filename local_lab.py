"""Reproducible TCP listener outage with no privileged operations."""
import json
import socket
from probe import probe

def run():
    with socket.socket() as listener:
        listener.bind(("127.0.0.1",0))
        listener.listen(4)
        port=listener.getsockname()[1]
        before=probe("127.0.0.1",port)
    during=probe("127.0.0.1",port)
    with socket.socket() as listener:
        listener.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
        listener.bind(("127.0.0.1",port))
        listener.listen(4)
        after=probe("127.0.0.1",port)
    return {"baseline":before,"outage":during,"recovery":after,
            "verified":before["ok"] and not during["ok"] and after["ok"]}

if __name__ == "__main__":
    result=run()
    print(json.dumps(result,indent=2))
    raise SystemExit(0 if result["verified"] else 1)
