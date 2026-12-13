"""Serves a directory on 127.0.0.1 at a port the system picks, for this run only.

Usage: python3 -I scripts/serve_harness.py DIRECTORY PORT_FILE

Binding port 0 means no other checkout or program can already hold the port.
Once listening, it writes the port number to PORT_FILE and serves until killed.
"""
import functools
import http.server
import sys

directory, port_file = sys.argv[1], sys.argv[2]
handler = functools.partial(http.server.SimpleHTTPRequestHandler, directory=directory)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
with open(port_file, "w") as out:
    out.write(str(server.server_address[1]))
server.serve_forever()
