"""Read-only TCP/DNS probe; execute inside a disposable lab."""
import argparse, json, socket, time

def probe(host, port, timeout=2):
    start = time.monotonic()
    try:
        addresses = socket.getaddrinfo(host, port, type=socket.SOCK_STREAM)
    except OSError as exc:
        return {"stage":"dns","ok":False,"error":str(exc)}
    try:
        with socket.create_connection((host, port), timeout=timeout):
            return {"stage":"tcp","ok":True,"addresses":sorted({x[4][0] for x in addresses}),
                    "elapsed_ms":round((time.monotonic()-start)*1000,2)}
    except OSError as exc:
        return {"stage":"tcp","ok":False,"error":str(exc)}

if __name__ == "__main__":
    p=argparse.ArgumentParser()
    p.add_argument("host")
    p.add_argument("port",type=int)
    a=p.parse_args()
    print(json.dumps(probe(a.host,a.port),indent=2))
