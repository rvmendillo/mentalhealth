#!/usr/bin/env python3
# Seal a Daylio backup for bundling in the app: python3 Tools/seal_daylio.py <backup.daylio> RenewedMind/Resources/Vault/daylio-backup.enc.json
# Prints a new random passphrase once. Keep it in a password manager; it is never stored anywhere else.
import sys, os, json, base64, secrets
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
src, out = sys.argv[1], sys.argv[2]
alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # 32 symbols, no 0/O/1/I
pw = "-".join("".join(secrets.choice(alphabet) for _ in range(4)) for _ in range(7))  # 28 chars = 140 bits
salt = os.urandom(16); iv = os.urandom(12); it = 600000
key = PBKDF2HMAC(algorithm=hashes.SHA256(), length=32, salt=salt, iterations=it).derive(pw.encode())
data = open(src, "rb").read()
ct = AESGCM(key).encrypt(iv, data, b"Renewed Mind Daylio backup v1")
b = lambda x: base64.b64encode(x).decode()
json.dump({"v": 1, "kdf": {"name": "PBKDF2", "hash": "SHA-256", "iterations": it, "salt": b(salt)}, "iv": b(iv), "data": b(ct)}, open(out, "w"))
# self-check
r = json.load(open(out)); k2 = PBKDF2HMAC(algorithm=hashes.SHA256(), length=32, salt=base64.b64decode(r["kdf"]["salt"]), iterations=it).derive(pw.encode())
assert AESGCM(k2).decrypt(base64.b64decode(r["iv"]), base64.b64decode(r["data"]), b"Renewed Mind Daylio backup v1") == data
print(pw)
