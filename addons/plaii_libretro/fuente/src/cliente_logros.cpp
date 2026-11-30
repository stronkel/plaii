#include <cstring>
#include "cliente_logros.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/utility_functions.hpp>

#include <vector>

#include "lector_chd.h"
#include "lector_comprimidos.h"

using namespace godot;

ClienteLogros *ClienteLogros::activo = nullptr;

ClienteLogros::ClienteLogros() {
	activo = this;
	cliente = rc_client_create(cb_leer, cb_servidor);
	rc_client_set_event_handler(cliente, cb_evento);
	rc_client_enable_logging(cliente, RC_CLIENT_LOG_LEVEL_WARN, cb_log);
	rc_client_set_hardcore_enabled(cliente, 0);
	// Discos: CHD con libchdr; BIN/CUE/ISO con el lector de rcheevos.
	static rc_hash_callbacks_t hash{};
	plaii_lector_discos(&hash.cdreader);
	plaii_lector_archivos(&hash.filereader);
	rc_client_set_hash_callbacks(cliente, &hash);
}

ClienteLogros::~ClienteLogros() {
	if (cliente) {
		rc_client_destroy(cliente);
		cliente = nullptr;
	}
	rc_libretro_memory_destroy(&regiones);
	if (activo == this) activo = nullptr;
}

void ClienteLogros::_bind_methods() {
	ClassDB::bind_method(D_METHOD("poner_servidor", "host"), &ClienteLogros::poner_servidor);
	ClassDB::bind_method(D_METHOD("agente"), &ClienteLogros::agente);
	ClassDB::bind_method(D_METHOD("iniciar_sesion_clave", "usuario", "clave"), &ClienteLogros::iniciar_sesion_clave);
	ClassDB::bind_method(D_METHOD("iniciar_sesion_token", "usuario", "token"), &ClienteLogros::iniciar_sesion_token);
	ClassDB::bind_method(D_METHOD("cerrar_sesion"), &ClienteLogros::cerrar_sesion);
	ClassDB::bind_method(D_METHOD("usuario"), &ClienteLogros::usuario);
	ClassDB::bind_method(D_METHOD("cargar_juego", "nucleo", "consola", "ruta"), &ClienteLogros::cargar_juego);
	ClassDB::bind_method(D_METHOD("descargar_juego"), &ClienteLogros::descargar_juego);
	ClassDB::bind_method(D_METHOD("frame"), &ClienteLogros::frame);
	ClassDB::bind_method(D_METHOD("inactivo"), &ClienteLogros::inactivo);
	ClassDB::bind_method(D_METHOD("reiniciar"), &ClienteLogros::reiniciar);
	ClassDB::bind_method(D_METHOD("poner_hardcore", "si"), &ClienteLogros::poner_hardcore);
	ClassDB::bind_method(D_METHOD("hardcore"), &ClienteLogros::hardcore);
	ClassDB::bind_method(D_METHOD("juego"), &ClienteLogros::juego);
	ClassDB::bind_method(D_METHOD("logros"), &ClienteLogros::logros);
	ClassDB::bind_method(D_METHOD("progreso"), &ClienteLogros::progreso);
	ClassDB::bind_method(D_METHOD("cargar_progreso", "datos"), &ClienteLogros::cargar_progreso);
	ClassDB::bind_method(D_METHOD("responder", "id", "cuerpo", "estado"), &ClienteLogros::responder);
	ClassDB::bind_method(D_METHOD("leer", "direccion", "n"), &ClienteLogros::leer);
	ClassDB::bind_method(D_METHOD("cambiar_disco", "ruta"), &ClienteLogros::cambiar_disco);
	ClassDB::bind_method(D_METHOD("hash_de", "consola", "ruta"), &ClienteLogros::hash_de);
	ClassDB::bind_method(D_METHOD("regiones_info"), &ClienteLogros::regiones_info);
	ADD_SIGNAL(MethodInfo("peticion", PropertyInfo(Variant::INT, "id"), PropertyInfo(Variant::STRING, "url"),
			PropertyInfo(Variant::STRING, "post"), PropertyInfo(Variant::STRING, "tipo")));
	ADD_SIGNAL(MethodInfo("sesion", PropertyInfo(Variant::BOOL, "ok"), PropertyInfo(Variant::STRING, "mensaje")));
	ADD_SIGNAL(MethodInfo("juego_cargado", PropertyInfo(Variant::BOOL, "ok"), PropertyInfo(Variant::STRING, "mensaje")));
	ADD_SIGNAL(MethodInfo("evento", PropertyInfo(Variant::STRING, "tipo"), PropertyInfo(Variant::DICTIONARY, "datos")));
}

// ---------- Servidor y sesión ----------

void ClienteLogros::poner_servidor(const String &host) {
	rc_client_set_host(cliente, host.is_empty() ? nullptr : host.utf8().get_data());
}

String ClienteLogros::agente() {
	char buf[128];
	rc_client_get_user_agent_clause(cliente, buf, sizeof(buf));
	return String::utf8(buf);
}

void ClienteLogros::iniciar_sesion_clave(const String &u, const String &clave) {
	rc_client_begin_login_with_password(cliente, u.utf8().get_data(), clave.utf8().get_data(), cb_sesion, this);
}

void ClienteLogros::iniciar_sesion_token(const String &u, const String &token) {
	rc_client_begin_login_with_token(cliente, u.utf8().get_data(), token.utf8().get_data(), cb_sesion, this);
}

void ClienteLogros::cerrar_sesion() {
	rc_client_logout(cliente);
}

Dictionary ClienteLogros::usuario() {
	Dictionary d;
	const rc_client_user_t *u = rc_client_get_user_info(cliente);
	if (!u) return d;
	d["nombre"] = String::utf8(u->display_name ? u->display_name : u->username);
	d["usuario"] = String::utf8(u->username ? u->username : "");
	d["token"] = String::utf8(u->token ? u->token : "");
	d["puntos"] = (int)u->score;
	d["puntos_casual"] = (int)u->score_casual;
	d["avatar"] = String::utf8(u->avatar_url ? u->avatar_url : "");
	return d;
}

void ClienteLogros::cb_sesion(int resultado, const char *mensaje, rc_client_t *, void *datos) {
	auto *self = (ClienteLogros *)datos;
	self->call_deferred("emit_signal", "sesion", resultado == RC_OK, String::utf8(mensaje ? mensaje : ""));
}

// ---------- Juego ----------

void ClienteLogros::cb_memoria_nucleo(uint32_t id, rc_libretro_core_memory_info_t *info) {
	size_t tam = 0;
	info->data = (activo && activo->nucleo) ? (uint8_t *)activo->nucleo->memoria(id, &tam) : nullptr;
	info->size = tam;
}

void ClienteLogros::cargar_juego(Object *p_nucleo, int consola, const String &ruta) {
	activo = this;
	// El núcleo en marcha (solo hay uno a la vez); el parámetro se acepta por claridad en GDScript.
	nucleo = Object::cast_to<NucleoLibretro>(p_nucleo);
	if (!nucleo) nucleo = NucleoLibretro::en_marcha();
	rc_libretro_memory_destroy(&regiones);
	consola_id = (uint32_t)consola;
	preparar_memoria();
	rc_client_begin_identify_and_load_game(cliente, (uint32_t)consola, ruta.utf8().get_data(), nullptr, 0, cb_juego, this);
}

void ClienteLogros::cb_juego(int resultado, const char *mensaje, rc_client_t *, void *datos) {
	auto *self = (ClienteLogros *)datos;
	self->call_deferred("emit_signal", "juego_cargado", resultado == RC_OK, String::utf8(mensaje ? mensaje : ""));
}

void ClienteLogros::descargar_juego() {
	rc_client_unload_game(cliente);
	rc_libretro_memory_destroy(&regiones);
	regiones = rc_libretro_memory_regions_t{};
	nucleo = nullptr;
}

uint32_t ClienteLogros::cb_leer(uint32_t direccion, uint8_t *buffer, uint32_t n, rc_client_t *) {
	if (!activo) return 0;
	// Mientras el núcleo aún no ha dado su memoria (PPSSPP la da al arrancar el juego, después de
	// cargarlo), se contesta con ceros: si se contestara «no existe», rcheevos desactivaría para
	// siempre los logros al comprobar sus direcciones al cargar.
	if (activo->regiones.total_size == 0) {
		memset(buffer, 0, n);
		return n;
	}
	return rc_libretro_memory_read(&activo->regiones, direccion, buffer, n);
}

// Algunos núcleos (mGBA) declaran su mapa de memoria en el primer frame: se rehace si cambia.
void ClienteLogros::preparar_memoria() {
	version_mapa = nucleo ? nucleo->version_mapa() : 0;
	rc_libretro_memory_destroy(&regiones);
	rc_libretro_memory_init(&regiones, nucleo ? nucleo->mapa_memoria() : nullptr, cb_memoria_nucleo, consola_id);
}

void ClienteLogros::frame() {
	if (nucleo && nucleo->version_mapa() != version_mapa) preparar_memoria();
	// PPSSPP (y otros) no dan su memoria hasta que el juego arranca en retro_run: se reintenta
	// cada medio segundo mientras no haya memoria (como hace RetroArch).
	else if (nucleo && regiones.total_size == 0 && ++frames_sin_memoria >= 30) {
		frames_sin_memoria = 0;
		preparar_memoria();
	}
	rc_client_do_frame(cliente);
}
void ClienteLogros::inactivo() { rc_client_idle(cliente); }
void ClienteLogros::reiniciar() { rc_client_reset(cliente); }
void ClienteLogros::poner_hardcore(bool si) { rc_client_set_hardcore_enabled(cliente, si ? 1 : 0); }
bool ClienteLogros::hardcore() { return rc_client_get_hardcore_enabled(cliente) != 0; }

Dictionary ClienteLogros::juego() {
	Dictionary d;
	const rc_client_game_t *g = rc_client_get_game_info(cliente);
	if (!g || g->id == 0) return d;
	rc_client_user_game_summary_t s{};
	rc_client_get_user_game_summary(cliente, &s);
	d["id"] = (int)g->id;
	d["titulo"] = String::utf8(g->title ? g->title : "");
	d["insignia"] = String::utf8(g->badge_url ? g->badge_url : "");
	d["total"] = (int)s.num_promoted_achievements;
	d["desbloqueados"] = (int)s.num_unlocked_achievements;
	d["puntos"] = (int)s.points_unlocked;
	d["puntos_total"] = (int)s.points_available;
	return d;
}

Dictionary ClienteLogros::a_diccionario(const rc_client_achievement_t *a) {
	Dictionary d;
	d["id"] = (int)a->id;
	d["titulo"] = String::utf8(a->title ? a->title : "");
	d["descripcion"] = String::utf8(a->description ? a->description : "");
	d["puntos"] = (int)a->points;
	d["desbloqueado"] = a->unlocked != RC_CLIENT_ACHIEVEMENT_UNLOCKED_NONE;
	d["fecha"] = (int64_t)a->unlock_time;
	d["progreso"] = String::utf8(a->measured_progress);
	d["porcentaje"] = a->measured_percent;
	d["insignia"] = String::utf8(a->badge_url ? a->badge_url : "");
	d["insignia_bloqueada"] = String::utf8(a->badge_locked_url ? a->badge_locked_url : "");
	return d;
}

Array ClienteLogros::logros() {
	Array res;
	rc_client_achievement_list_t *lista = rc_client_create_achievement_list(cliente,
			RC_CLIENT_ACHIEVEMENT_CATEGORY_PROMOTED, RC_CLIENT_ACHIEVEMENT_LIST_GROUPING_LOCK_STATE);
	if (!lista) return res;
	for (uint32_t b = 0; b < lista->num_buckets; b++)
		for (uint32_t i = 0; i < lista->buckets[b].num_achievements; i++) {
			// Los avisos del servidor («Warning: Unknown Emulator»…) no son logros de verdad.
			if (lista->buckets[b].achievements[i]->id >= 101000000u) continue;
			res.append(a_diccionario(lista->buckets[b].achievements[i]));
		}
	rc_client_destroy_achievement_list(lista);
	return res;
}

PackedByteArray ClienteLogros::progreso() {
	PackedByteArray res;
	size_t tam = rc_client_progress_size(cliente);
	if (!tam) return res;
	res.resize(tam);
	if (rc_client_serialize_progress_sized(cliente, res.ptrw(), tam) != RC_OK) res.clear();
	return res;
}

bool ClienteLogros::cargar_progreso(const PackedByteArray &datos) {
	if (datos.is_empty()) return rc_client_deserialize_progress_sized(cliente, nullptr, 0) == RC_OK;
	return rc_client_deserialize_progress_sized(cliente, datos.ptr(), datos.size()) == RC_OK;
}

void ClienteLogros::cambiar_disco(const String &ruta) {
	rc_client_begin_identify_and_change_media(cliente, ruta.utf8().get_data(), nullptr, 0, cb_juego, this);
}

// Para comprobar el lector de discos (pruebas).
String ClienteLogros::hash_de(int consola, const String &ruta) {
	static rc_hash_cdreader_t lector{};
	plaii_lector_discos(&lector);
	rc_hash_init_custom_cdreader(&lector);
	static rc_hash_filereader_t archivos{};
	plaii_lector_archivos(&archivos);
	rc_hash_init_custom_filereader(&archivos);
	char h[33] = {0};
	if (!rc_hash_generate_from_file(h, (uint32_t)consola, ruta.utf8().get_data())) return String();
	return String(h);
}

PackedByteArray ClienteLogros::leer(int direccion, int n) {
	PackedByteArray res;
	res.resize(n);
	uint32_t l = rc_libretro_memory_read(&regiones, (uint32_t)direccion, res.ptrw(), (uint32_t)n);
	res.resize(l);
	return res;
}

String ClienteLogros::regiones_info() {
	String s = String::num_int64(regiones.count) + " regiones, total " + String::num_int64(regiones.total_size);
	for (unsigned i = 0; i < regiones.count && i < 8; i++)
		s += " | " + String::num_int64(regiones.size[i]) + (regiones.data[i] ? "" : " (vacía)");
	return s;
}

// ---------- Eventos ----------

void ClienteLogros::cb_evento(const rc_client_event_t *ev, rc_client_t *) {
	if (!activo) return;
	String tipo;
	Dictionary d;
	switch (ev->type) {
		case RC_CLIENT_EVENT_ACHIEVEMENT_TRIGGERED:
			tipo = ev->achievement->id >= 101000000u ? "aviso" : "logro";
			d = a_diccionario(ev->achievement);
			break;
		case RC_CLIENT_EVENT_GAME_COMPLETED: tipo = "completado"; break;
		case RC_CLIENT_EVENT_ACHIEVEMENT_PROGRESS_INDICATOR_SHOW:
		case RC_CLIENT_EVENT_ACHIEVEMENT_PROGRESS_INDICATOR_UPDATE: tipo = "progreso"; d = a_diccionario(ev->achievement); break;
		case RC_CLIENT_EVENT_ACHIEVEMENT_CHALLENGE_INDICATOR_SHOW: tipo = "desafio"; d = a_diccionario(ev->achievement); break;
		case RC_CLIENT_EVENT_RESET: tipo = "reiniciar"; break;
		case RC_CLIENT_EVENT_SERVER_ERROR:
			tipo = "error";
			d["mensaje"] = String::utf8(ev->server_error && ev->server_error->error_message ? ev->server_error->error_message : "");
			break;
		case RC_CLIENT_EVENT_DISCONNECTED: tipo = "desconectado"; break;
		case RC_CLIENT_EVENT_RECONNECTED: tipo = "reconectado"; break;
		default: return;
	}
	activo->emit_signal("evento", tipo, d);
}

void ClienteLogros::cb_log(const char *mensaje, const rc_client_t *) {
	UtilityFunctions::print("[logros] ", String::utf8(mensaje));
}

// ---------- HTTP (lo hace GDScript) ----------

void ClienteLogros::cb_servidor(const rc_api_request_t *req, rc_client_server_callback_t cb, void *datos, rc_client_t *) {
	if (!activo) return;
	int id = activo->siguiente++;
	activo->pendientes[id] = {cb, datos};
	activo->call_deferred("emit_signal", "peticion", id, String::utf8(req->url),
			String::utf8(req->post_data ? req->post_data : ""), String::utf8(req->content_type ? req->content_type : ""));
}

void ClienteLogros::responder(int id, const PackedByteArray &cuerpo, int estado) {
	auto it = pendientes.find(id);
	if (it == pendientes.end()) return;
	Pendiente p = it->second;
	pendientes.erase(it);
	std::vector<char> texto(cuerpo.size() + 1, 0);
	if (cuerpo.size()) memcpy(texto.data(), cuerpo.ptr(), cuerpo.size());
	rc_api_server_response_t r{};
	r.body = texto.data();
	r.body_length = cuerpo.size();
	r.http_status_code = estado;
	activo = this;
	p.cb(&r, p.datos);
}
