extends Node

# Cliente Cloud Firestore REST oficial para CAOS COLOMBIA (Proyecto: caos-colombia)
# - Registro/Login sincronizado en Firestore + respaldo local multi-cuenta (funciona 100% en local PC y en celular).
# - Salas privadas online en vivo (rooms/{code}/players y rooms/{code}/messages).
# - Verificador de actualizaciones contra https://caos-colombia.web.app/version.json.

const PROJECT_ID := "caos-colombia"
const FIRESTORE_BASE := "https://firestore.googleapis.com/v1/projects/caos-colombia/databases/(default)/documents"
const PUBLIC_WEB_URL := "https://caos-colombia.web.app"
const LOCAL_ACCOUNTS_PATH := "user://caos_accounts_db.json"
const CURRENT_VERSION := "0.1.2"

func _sha256(txt: String) -> String:
	return (txt.strip_edges().to_lower() + "::caos_colombia_2026_salt").sha256_text()

func _make_hint(answer: String) -> String:
	var a = answer.strip_edges()
	if a.length() <= 2:
		return "Tiene %d caracteres." % a.length()
	var first_c = a.substr(0, 1).to_upper()
	var last_c = a.substr(a.length() - 1, 1).to_lower()
	return "Pista: empieza por '%s', termina en '%s' y tiene %d letras." % [first_c, last_c, a.length()]

func _gen_player_id() -> String:
	return "#BOG-%04d" % randi_range(1000, 9999)

func _gen_backup_code() -> String:
	return "CAOS-%04d" % randi_range(1000, 9999)

func _fs_str(val: String) -> Dictionary:
	return {"stringValue": val}

func _fs_int(val: int) -> Dictionary:
	return {"integerValue": str(val)}

func _get_str(fields: Dictionary, key: String, fallback: String = "") -> String:
	if fields.has(key) and fields[key] is Dictionary and fields[key].has("stringValue"):
		return str(fields[key]["stringValue"])
	return fallback

func _get_int(fields: Dictionary, key: String, fallback: int = 0) -> int:
	if fields.has(key) and fields[key] is Dictionary and fields[key].has("integerValue"):
		return int(fields[key]["integerValue"])
	return fallback

func _load_local_db() -> Dictionary:
	if not FileAccess.file_exists(LOCAL_ACCOUNTS_PATH):
		return {}
	var f = FileAccess.open(LOCAL_ACCOUNTS_PATH, FileAccess.READ)
	if not f: return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if parsed is Dictionary else {}

func _save_local_account(ukey: String, rec: Dictionary) -> void:
	var db = _load_local_db()
	db[ukey] = rec
	var f = FileAccess.open(LOCAL_ACCOUNTS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(db))
		f.close()

func _http_json(url: String, method: int = HTTPClient.METHOD_GET, body_dict: Dictionary = {}) -> Dictionary:
	var http = HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var headers = PackedStringArray(["Content-Type: application/json"])
	var payload = JSON.stringify(body_dict) if not body_dict.is_empty() else ""
	var err = http.request(url, headers, method, payload)
	if err != OK:
		http.queue_free()
		return {"ok": false, "code": 0, "data": {}}
	var res = await http.request_completed
	http.queue_free()
	var status_code: int = res[1]
	var body_bytes: PackedByteArray = res[3]
	var text = body_bytes.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	return {
		"ok": (status_code >= 200 and status_code < 300),
		"code": status_code,
		"data": parsed if parsed is Dictionary else {}
	}

func register_account(username_raw: String, password: String, question: String, answer: String) -> Dictionary:
	var uname = username_raw.strip_edges()
	var ukey = uname.to_lower().replace(" ", "_")
	if ukey.length() < 3 or password.length() < 4 or answer.strip_edges().length() < 2:
		return {"ok": false, "msg": "Usuario (min. 3), contrasena (min. 4) y respuesta secreta requeridos."}

	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var check = await _http_json(doc_url, HTTPClient.METHOD_GET)
	if check["ok"]:
		return {"ok": false, "msg": "Ese nombre de usuario ya existe. Inicia sesion o elige otro."}

	var pid = _gen_player_id()
	var bcode = _gen_backup_code()
	var hint = _make_hint(answer)
	var now_s = int(Time.get_unix_time_from_system())
	var pw_h = _sha256(password)
	var ans_h = _sha256(answer)
	var bcode_h = _sha256(bcode)

	var fields = {
		"username": _fs_str(ukey),
		"player_id": _fs_str(pid),
		"password_hash": _fs_str(pw_h),
		"secret_question": _fs_str(question),
		"secret_answer_hash": _fs_str(ans_h),
		"secret_hint": _fs_str(hint),
		"backup_code_hash": _fs_str(bcode_h),
		"profile": {"mapValue": {"fields": {
			"display_name": _fs_str(uname),
			"level": _fs_int(GameState.player_level),
			"tokens": _fs_int(GameState.tokens)
		}}},
		"updated_at": _fs_int(now_s)
	}
	var save_res = await _http_json(doc_url, HTTPClient.METHOD_PATCH, {"fields": fields})

	_save_local_account(ukey, {
		"username": uname, "player_id": pid, "password_hash": pw_h,
		"secret_question": question, "secret_answer_hash": ans_h,
		"secret_hint": hint, "backup_code_hash": bcode_h,
		"level": GameState.player_level, "tokens": GameState.tokens
	})
	GameState.set_logged_account(uname, ukey, pid, question, ans_h, hint, bcode_h, pw_h)
	return {
		"ok": true, "player_id": pid, "backup_code": bcode,
		"hint": hint, "cloud_synced": save_res["ok"]
	}

func login_account(username_raw: String, password: String) -> Dictionary:
	var uname = username_raw.strip_edges()
	var ukey = uname.to_lower().replace(" ", "_")
	if ukey.length() < 3 or password.length() < 4:
		return {"ok": false, "msg": "Ingresa tu usuario y contrasena."}

	var pw_h = _sha256(password)
	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var res = await _http_json(doc_url, HTTPClient.METHOD_GET)

	if res["ok"] and res["data"].has("fields"):
		var f: Dictionary = res["data"]["fields"]
		if _get_str(f, "password_hash") != pw_h:
			return {"ok": false, "msg": "Contrasena incorrecta. Usa 'Olvidaste tu contrasena' para ver tu pista."}
		var pf: Dictionary = f.get("profile", {}).get("mapValue", {}).get("fields", {})
		var disp_name = _get_str(pf, "display_name", uname)
		var pid = _get_str(f, "player_id", _gen_player_id())
		GameState.player_level = max(GameState.player_level, _get_int(pf, "level", 1))
		GameState.tokens = max(GameState.tokens, _get_int(pf, "tokens", 45))
		GameState.set_logged_account(
			disp_name, ukey, pid,
			_get_str(f, "secret_question"), _get_str(f, "secret_answer_hash"),
			_get_str(f, "secret_hint"), _get_str(f, "backup_code_hash"), pw_h
		)
		return {"ok": true, "player_id": pid, "msg": "Bienvenido de vuelta, %s!" % disp_name}

	# Respaldo local multi-cuenta (siempre funciona en PC local y offline!)
	var db = _load_local_db()
	if db.has(ukey):
		var rec: Dictionary = db[ukey]
		if str(rec.get("password_hash", "")) != pw_h:
			return {"ok": false, "msg": "Contrasena incorrecta."}
		GameState.set_logged_account(
			str(rec.get("username", uname)), ukey, str(rec.get("player_id", _gen_player_id())),
			str(rec.get("secret_question", "")), str(rec.get("secret_answer_hash", "")),
			str(rec.get("secret_hint", "")), str(rec.get("backup_code_hash", "")), pw_h
		)
		return {"ok": true, "player_id": GameState.player_id, "msg": "Sesion iniciada."}

	if GameState.account_key == ukey and GameState.local_password_hash == pw_h:
		GameState.is_logged_in = true
		GameState.save_profile()
		return {"ok": true, "player_id": GameState.player_id, "msg": "Sesion iniciada."}
	return {"ok": false, "msg": "Usuario no encontrado. Crea tu cuenta primero."}

func fetch_recovery_info(username_raw: String) -> Dictionary:
	var ukey = username_raw.strip_edges().to_lower().replace(" ", "_")
	if ukey.length() < 3:
		return {"ok": false, "msg": "Escribe tu nombre de usuario primero."}
	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var res = await _http_json(doc_url, HTTPClient.METHOD_GET)
	if res["ok"] and res["data"].has("fields"):
		var f: Dictionary = res["data"]["fields"]
		return {
			"ok": true,
			"question": _get_str(f, "secret_question", "Tu pregunta secreta"),
			"hint": _get_str(f, "secret_hint", "Usa tu respuesta secreta o Codigo de Respaldo.")
		}
	var db = _load_local_db()
	if db.has(ukey):
		return {"ok": true, "question": str(db[ukey].get("secret_question", "")), "hint": str(db[ukey].get("secret_hint", ""))}
	return {"ok": false, "msg": "No encontramos ese usuario."}

func reset_password(username_raw: String, answer_or_code: String, new_password: String) -> Dictionary:
	var ukey = username_raw.strip_edges().to_lower().replace(" ", "_")
	if new_password.length() < 4:
		return {"ok": false, "msg": "La nueva contrasena debe tener minimo 4 caracteres."}
	var test_h = _sha256(answer_or_code)
	var new_pw_h = _sha256(new_password)

	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var res = await _http_json(doc_url, HTTPClient.METHOD_GET)
	if res["ok"] and res["data"].has("fields"):
		var f: Dictionary = res["data"]["fields"]
		var ok_ans = (_get_str(f, "secret_answer_hash") == test_h)
		var ok_code = (_get_str(f, "backup_code_hash") == test_h)
		if not ok_ans and not ok_code:
			return {"ok": false, "msg": "Respuesta o codigo incorrecto. Revisa la pista e intentalo de nuevo."}
		var patch_url = "%s?updateMask.fieldPaths=password_hash&updateMask.fieldPaths=updated_at" % doc_url
		await _http_json(patch_url, HTTPClient.METHOD_PATCH, {
			"fields": {
				"password_hash": _fs_str(new_pw_h),
				"updated_at": _fs_int(int(Time.get_unix_time_from_system()))
			}
		})
		var db = _load_local_db()
		if db.has(ukey):
			db[ukey]["password_hash"] = new_pw_h
			_save_local_account(ukey, db[ukey])
		return {"ok": true, "msg": "Contrasena actualizada! Ya puedes iniciar sesion."}

	var db2 = _load_local_db()
	if db2.has(ukey) and (str(db2[ukey].get("secret_answer_hash", "")) == test_h or str(db2[ukey].get("backup_code_hash", "")) == test_h):
		db2[ukey]["password_hash"] = new_pw_h
		_save_local_account(ukey, db2[ukey])
		return {"ok": true, "msg": "Contrasena actualizada!"}
	return {"ok": false, "msg": "No pudimos verificar la cuenta."}

func sync_profile() -> void:
	if not GameState.is_logged_in or GameState.account_key.is_empty():
		return
	var doc_url = "%s/accounts/%s?updateMask.fieldPaths=profile&updateMask.fieldPaths=updated_at" % [FIRESTORE_BASE, GameState.account_key.uri_encode()]
	_http_json(doc_url, HTTPClient.METHOD_PATCH, {
		"fields": {
			"profile": {"mapValue": {"fields": {
				"display_name": _fs_str(GameState.player_name),
				"level": _fs_int(GameState.player_level),
				"tokens": _fs_int(GameState.tokens)
			}}},
			"updated_at": _fs_int(int(Time.get_unix_time_from_system()))
		}
	})

# === SALAS ONLINE REALES EN FIRESTORE (invitar, unirse, ver escuadron y chat en vivo) ===
func ensure_room_and_presence(room_code: String) -> Dictionary:
	var code = room_code.strip_edges().to_upper()
	if code.length() < 4: return {"ok": false}
	var now_s = int(Time.get_unix_time_from_system())
	var room_url = "%s/rooms/%s" % [FIRESTORE_BASE, code.uri_encode()]
	var check = await _http_json(room_url, HTTPClient.METHOD_GET)
	if not check["ok"]:
		await _http_json(room_url, HTTPClient.METHOD_PATCH, {
			"fields": {
				"code": _fs_str(code),
				"host_id": _fs_str(GameState.player_id),
				"host_name": _fs_str(GameState.player_name.left(40)),
				"mode": _fs_str(GameState.match_mode),
				"status": _fs_str("lobby"),
				"created_at": _fs_int(now_s),
				"updated_at": _fs_int(now_s)
			}
		})
	var safe_pid = GameState.player_id.replace("#", "")
	var p_url = "%s/rooms/%s/players/%s" % [FIRESTORE_BASE, code.uri_encode(), safe_pid.uri_encode()]
	var pres = await _http_json(p_url, HTTPClient.METHOD_PATCH, {
		"fields": {
			"name": _fs_str(GameState.player_name.left(40)),
			"player_id": _fs_str(GameState.player_id),
			"state": _fs_str("lobby"),
			"updated_at": _fs_int(now_s)
		}
	})
	return {"ok": pres["ok"], "code": code}

func join_room(room_code_raw: String) -> Dictionary:
	var code = room_code_raw.strip_edges().to_upper()
	if code.length() < 4:
		return {"ok": false, "msg": "Codigo de sala invalido (ej. BOG-1234)."}
	var room_url = "%s/rooms/%s" % [FIRESTORE_BASE, code.uri_encode()]
	var check = await _http_json(room_url, HTTPClient.METHOD_GET)
	if not check["ok"]:
		# Si aun no existia, la creamos igual para que nunca se bloqueen al unirse
		await ensure_room_and_presence(code)
	else:
		var safe_pid = GameState.player_id.replace("#", "")
		var p_url = "%s/rooms/%s/players/%s" % [FIRESTORE_BASE, code.uri_encode(), safe_pid.uri_encode()]
		await _http_json(p_url, HTTPClient.METHOD_PATCH, {
			"fields": {
				"name": _fs_str(GameState.player_name.left(40)),
				"player_id": _fs_str(GameState.player_id),
				"state": _fs_str("lobby"),
				"updated_at": _fs_int(int(Time.get_unix_time_from_system()))
			}
		})
	GameState.room_code = code
	return {"ok": true, "msg": "Te uniste a la sala %s!" % code}

func fetch_room_players(room_code: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var url = "%s/rooms/%s/players" % [FIRESTORE_BASE, room_code.uri_encode()]
	var res = await _http_json(url, HTTPClient.METHOD_GET)
	if res["ok"] and res["data"].has("documents"):
		var now_s = int(Time.get_unix_time_from_system())
		for doc in res["data"]["documents"]:
			var f: Dictionary = doc.get("fields", {})
			var upd = _get_int(f, "updated_at", now_s)
			if abs(now_s - upd) < 180:
				out.append({
					"name": _get_str(f, "name", "Jugador"),
					"player_id": _get_str(f, "player_id", "")
				})
	return out

func send_room_chat(room_code: String, sender: String, text: String) -> void:
	var msg_id = "m_%d_%d" % [int(Time.get_unix_time_from_system()), randi_range(100, 999)]
	var url = "%s/rooms/%s/messages/%s" % [FIRESTORE_BASE, room_code.uri_encode(), msg_id]
	_http_json(url, HTTPClient.METHOD_PATCH, {
		"fields": {
			"sender": _fs_str(sender.left(40)),
			"sender_id": _fs_str(GameState.player_id),
			"text": _fs_str(text.left(240)),
			"created_at": _fs_int(int(Time.get_unix_time_from_system()))
		}
	})

func fetch_room_messages(room_code: String) -> Array[String]:
	var out: Array[String] = []
	var url = "%s/rooms/%s/messages" % [FIRESTORE_BASE, room_code.uri_encode()]
	var res = await _http_json(url, HTTPClient.METHOD_GET)
	if res["ok"] and res["data"].has("documents"):
		var items: Array[Dictionary] = []
		for doc in res["data"]["documents"]:
			var f: Dictionary = doc.get("fields", {})
			items.append({
				"ts": _get_int(f, "created_at", 0),
				"line": "[%s] %s" % [_get_str(f, "sender", "Jugador"), _get_str(f, "text", "")]
			})
		items.sort_custom(func(a, b): return a["ts"] < b["ts"])
		for it in items.slice(max(0, items.size() - 12)):
			out.append(it["line"])
	return out

func check_for_updates() -> Dictionary:
	var res = await _http_json(PUBLIC_WEB_URL + "/version.json?t=" + str(int(Time.get_unix_time_from_system())), HTTPClient.METHOD_GET)
	if res["ok"] and res["data"].has("version"):
		var latest = str(res["data"]["version"])
		return {
			"ok": true,
			"has_update": (latest != CURRENT_VERSION),
			"latest": latest,
			"android_url": str(res["data"].get("android_url", PUBLIC_WEB_URL)),
			"web_url": str(res["data"].get("web_url", PUBLIC_WEB_URL)),
			"notes": str(res["data"].get("notes", ""))
		}
	return {"ok": false, "has_update": false, "latest": CURRENT_VERSION}
