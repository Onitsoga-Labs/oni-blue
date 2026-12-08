# python3 mcp-slice.py <server command...>: over MCP, slice a 20 mm cube (/tmp/cube.stl)
# on a Prusa MK4S and download the G-code to /tmp/pancake-cube.gcode.
import json, re, subprocess, sys

v = [(x * 20, y * 20, z * 20) for x in (0, 1) for y in (0, 1) for z in (0, 1)]
f = [(0, 2, 1), (1, 2, 3), (4, 5, 6), (5, 7, 6), (0, 1, 4), (1, 5, 4),
     (2, 6, 3), (3, 6, 7), (0, 4, 2), (2, 4, 6), (1, 3, 5), (3, 7, 5)]
with open('/tmp/cube.stl', 'w') as o:
    o.write('solid c\n' + ''.join(
        ' facet normal 0 0 0\n  outer loop\n' + ''.join('   vertex %g %g %g\n' % v[i] for i in t)
        + '  endloop\n endfacet\n' for t in f) + 'endsolid c\n')

p = subprocess.Popen(sys.argv[1:], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                     stderr=open('/tmp/mcp-err2.log', 'w'), text=True)
n = [0]


def send(o):
    p.stdin.write(json.dumps(o) + '\n')
    p.stdin.flush()


def call(method, params=None):
    n[0] += 1
    send({'jsonrpc': '2.0', 'id': n[0], 'method': method, 'params': params or {}})
    while True:
        line = p.stdout.readline()
        if not line:
            raise SystemExit('EOF from server')
        m = json.loads(line)
        if m.get('id') == n[0]:
            return m


def tool(name, **a):
    r = call('tools/call', {'name': name, 'arguments': a})
    return ' '.join(c.get('text', '') for c in r.get('result', {}).get('content', [])) or json.dumps(r.get('error'))


call('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {},
                    'clientInfo': {'name': 'oni-test', 'version': '1'}})
send({'jsonrpc': '2.0', 'method': 'notifications/initialized'})
t = tool('slice_model', file_path='/tmp/cube.stl', printer='Prusa MK4S 0.4 nozzle', wait_seconds=55)
print('slice:', t[:300].replace('\n', ' '))
m = re.search(r'"id": "([0-9a-f]{16,})"', t)
if m:
    for _ in range(4):
        t = tool('get_job', job_id=m.group(1), wait_seconds=55)
        if re.search(r'succeeded|done|finished|complete', t, re.I):
            break
    print('job:', t[:300].replace('\n', ' '))
    print('download:', tool('download_job', job_id=m.group(1), output_path='/tmp/pancake-cube.gcode')[:300])
p.stdin.close()
p.wait(timeout=30)
