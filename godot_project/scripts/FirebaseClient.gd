extends Node

# Cliente Cloud Firestore REST oficial para CAOS COLOMBIA (Proyecto: caos-colombia)
# Funciona en Android APK, PC Windows y Web/iOS sin dependencias nativas externas.

const PROJECT_ID := "caos-colombia"
const FIRESTORE_BASE := "https://firestore.googleapis.com/v1/projects/caos-colombia/databases/(default)/documents"
const PUBLIC_WEB_URL := "https://caos-colombia.web.app"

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
		return {"ok": false, "msg": "Usuario (mín. 3), contraseña (mín. 4) y respuesta secreta requeridos."}

	# Verificar si ya existe en Firestore
	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var check = await _http_json(doc_url, HTTPClient.METHOD_GET)
	if check["ok"]:
		return {"ok": false, "msg": "Ese nombre de usuario ya existe. Inicia sesión o elige otro."}

	var pid = _gen_player_id()
	var bcode = _gen_backup_code()
	var hint = _make_hint(answer)
	var now_s = int(Time.get_unix_time_from_system())

	var fields = {
		"username": _fs_str(ukey),
		"player_id": _fs_str(pid),
		"password_hash": _fs_str(_sha256(password)),
		"secret_question": _fs_str(question),
		"secret_answer_hash": _fs_str(_sha256(answer)),
		"secret_hint": _fs_str(hint),
		"backup_code_hash": _fs_str(_sha256(bcode)),
		"profile": {"mapValue": {"fields": {
			"display_name": _fs_str(uname),
			"level": _fs_int(GameState.player_level),
			"tokens": _fs_int(GameState.tokens)
		}}},
		"updated_at": _fs_int(now_s)
	}
	var save_res = await _http_json(doc_url, HTTPClient.METHOD_PATCH, {"fields": fields})

	# Guardar sesión localmente (funciona incluso offline si la red falla temporalmente)
	GameState.set_logged_account(uname, ukey, pid, question, _sha256(answer), hint, _sha256(bcode), _sha256(password))
	return {
		"ok": true,
		"player_id": pid,
		"backup_code": bcode,
		"hint": hint,
		"cloud_synced": save_res["ok"]
	}

func login_account(username_raw: String, password: String) -> Dictionary:
	var uname = username_raw.strip_edges()
	var ukey = uname.to_lower().replace(" ", "_")
	if ukey.length() < 3 or password.length() < 4:
		return {"ok": false, "msg": "Ingresa tu usuario y contraseña."}

	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var res = await _http_json(doc_url, HTTPClient.METHOD_GET)
	var pw_h = _sha256(password)

	if res["ok"] and res["data"].has("fields"):
		var f: Dictionary = res["data"]["fields"]
		if _get_str(f, "password_hash") != pw_h:
			return {"ok": false, "msg": "Contraseña incorrecta. Usa '¿Olvidaste tu contraseña?' para ver tu pista."}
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
		return {"ok": true, "player_id": pid, "msg": "¡Bienvenido de vuelta, %s!" % disp_name}

	# Fallback si es la misma cuenta guardada localmente en este dispositivo
	if GameState.account_key == ukey and GameState.local_password_hash == pw_h:
		GameState.is_logged_in = true
		GameState.save_profile()
		return {"ok": true, "player_id": GameState.player_id, "msg": "Sesión iniciada localmente."}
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
			"hint": _get_str(f, "secret_hint", "Usa tu respuesta secreta o Código de Respaldo.")
		}
	if GameState.account_key == ukey and not GameState.secret_question.is_empty():
		return {"ok": true, "question": GameState.secret_question, "hint": GameState.secret_hint}
	return {"ok": false, "msg": "No encontramos ese usuario."}

func reset_password(username_raw: String, answer_or_code: String, new_password: String) -> Dictionary:
	var ukey = username_raw.strip_edges().to_lower().replace(" ", "_")
	if new_password.length() < 4:
		return {"ok": false, "msg": "La nueva contraseña debe tener mínimo 4 caracteres."}
	var test_h = _sha256(answer_or_code)
	var new_pw_h = _sha256(new_password)

	var doc_url = "%s/accounts/%s" % [FIRESTORE_BASE, ukey.uri_encode()]
	var res = await _http_json(doc_url, HTTPClient.METHOD_GET)
	if res["ok"] and res["data"].has("fields"):
		var f: Dictionary = res["data"]["fields"]
		var ok_ans = (_get_str(f, "secret_answer_hash") == test_h)
		var ok_code = (_get_str(f, "backup_code_hash") == test_h)
		if not ok_ans and not ok_code:
			return {"ok": false, "msg": "Respuesta o código incorrecto. Revisa la pista e inténtalo de nuevo."}
		var patch_url = "%s?updateMask.fieldPaths=password_hash&updateMask.fieldPaths=updated_at" % doc_url
		await _http_json(patch_url, HTTPClient.METHOD_PATCH, {
			"fields": {
				"password_hash": _fs_str(new_pw_h),
				"updated_at": _fs_int(int(Time.get_unix_time_from_system()))
			}
		})
		if GameState.account_key == ukey:
			GameState.local_password_hash = new_pw_h
			GameState.save_profile()
		return {"ok": true, "msg": "¡Contraseña actualizada! Ya puedes iniciar sesión."}

	if GameState.account_key == ukey and (GameState.secret_answer_hash == test_h or GameState.backup_code_hash == test_h):
		GameState.local_password_hash = new_pw_h
		GameState.save_profile()
		return {"ok": true, "msg": "¡Contraseña actualizada localmente!"}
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
