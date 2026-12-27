"""Count ready endpoints without confusing an API failure with an outage."""
import json
import sys

def ready_count(payload):
    items = payload["items"]
    if not isinstance(items, list):
        raise ValueError("EndpointSlice items must be an array")
    return sum((e.get("conditions") or {}).get("ready") is True
               for item in items for e in (item.get("endpoints") or []))

if __name__ == "__main__":
    print(ready_count(json.load(sys.stdin)))
