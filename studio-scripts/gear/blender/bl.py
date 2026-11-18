import socket, json, sys
def send(cmd, params=None, timeout=120):
    s=socket.create_connection(("127.0.0.1",9876),timeout=timeout)
    s.sendall(json.dumps({"type":cmd,"params":params or {}}).encode())
    buf=b""
    while True:
        chunk=s.recv(65536)
        if not chunk: break
        buf+=chunk
        try:
            return json.loads(buf.decode())
        except Exception:
            continue
    return json.loads(buf.decode())
if __name__=="__main__":
    cmd=sys.argv[1]
    if cmd=="exec":
        cmd="execute_code"
        params={"code":open(sys.argv[2]).read()}
    else:
        params=json.loads(sys.argv[2]) if len(sys.argv)>2 else {}
    print(json.dumps(send(cmd,params))[:4000])
