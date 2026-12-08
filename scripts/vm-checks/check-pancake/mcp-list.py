# python3 mcp-list.py <server command...>: an MCP client's first steps over stdio
# (initialize, tools/list), then a clean close. Prints "tools: N name, name, ...".
import json, subprocess, sys

p = subprocess.Popen(sys.argv[1:], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                     stderr=open('/tmp/mcp-err.log', 'w'), text=True)


def send(o):
    p.stdin.write(json.dumps(o) + '\n')
    p.stdin.flush()


def recv(i):
    while True:
        line = p.stdout.readline()
        if not line:
            raise SystemExit('EOF from server')
        m = json.loads(line)
        if m.get('id') == i:
            return m


send({'jsonrpc': '2.0', 'id': 1, 'method': 'initialize', 'params': {
    'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'oni-test', 'version': '1'}}})
print('server:', recv(1).get('result', {}).get('serverInfo'))
send({'jsonrpc': '2.0', 'method': 'notifications/initialized'})
send({'jsonrpc': '2.0', 'id': 2, 'method': 'tools/list'})
tools = recv(2)['result']['tools']
print('tools:', len(tools), ', '.join(t['name'] for t in tools))
p.stdin.close()
p.wait(timeout=20)
print('exit', p.returncode)
