#include "discord_ipc.h"

#include <godot_cpp/core/class_db.hpp>
#include <cstdint>
#include <cstdlib>
#include <cstring>

#ifdef _WIN32
#include <windows.h>
#else
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <sys/time.h>
#ifndef MSG_NOSIGNAL
#define MSG_NOSIGNAL 0   // macOS: no existe; SIGPIPE ya se ignora al cargar la extensión
#endif
#endif

DiscordIPC::~DiscordIPC() { cerrar(); }

bool DiscordIPC::conectado() const {
#ifdef _WIN32
	return tuberia != nullptr;
#else
	return sock >= 0;
#endif
}

void DiscordIPC::cerrar() {
#ifdef _WIN32
	if (tuberia) CloseHandle((HANDLE)tuberia);
	tuberia = nullptr;
#else
	if (sock >= 0) ::close(sock);
	sock = -1;
#endif
}

bool DiscordIPC::escribir(const void *d, size_t n) {
#ifdef _WIN32
	DWORD w = 0;
	return WriteFile((HANDLE)tuberia, d, (DWORD)n, &w, nullptr) && w == n;
#else
	const char *p = (const char *)d;
	while (n > 0) {
		ssize_t r = ::send(sock, p, n, MSG_NOSIGNAL);
		if (r <= 0) return false;
		p += r;
		n -= (size_t)r;
	}
	return true;
#endif
}

bool DiscordIPC::leer(void *d, size_t n) {
#ifdef _WIN32
	char *p = (char *)d;
	while (n > 0) {
		DWORD r = 0;
		if (!ReadFile((HANDLE)tuberia, p, (DWORD)n, &r, nullptr) || r == 0) return false;
		p += r;
		n -= r;
	}
	return true;
#else
	char *p = (char *)d;
	while (n > 0) {
		ssize_t r = ::recv(sock, p, n, 0);
		if (r <= 0) return false;
		p += r;
		n -= (size_t)r;
	}
	return true;
#endif
}

// Marco: op (int32 LE), longitud (int32 LE), JSON.
bool DiscordIPC::enviar(int op, const std::string &json) {
	if (!conectado()) return false;
	int32_t cab[2] = {op, (int32_t)json.size()};
	if (!escribir(cab, sizeof(cab)) || !escribir(json.data(), json.size())) {
		err = "Se perdió la conexión con Discord.";
		cerrar();
		return false;
	}
	return true;
}

bool DiscordIPC::recibir(std::string &json) {
	int32_t cab[2] = {0, 0};
	if (!leer(cab, sizeof(cab)) || cab[1] < 0 || cab[1] > 65536) {
		err = "Discord no respondió.";
		cerrar();
		return false;
	}
	json.resize((size_t)cab[1]);
	if (cab[1] > 0 && !leer(&json[0], (size_t)cab[1])) {
		cerrar();
		return false;
	}
	if (cab[0] == 2) {   // CLOSE: Discord rechazó (p. ej. ID de aplicación no válido)
		err = "Discord cerró la conexión: " + json;
		cerrar();
		return false;
	}
	return true;
}

bool DiscordIPC::conectar(const String &id_aplicacion) {
	cerrar();
	err.clear();
#ifdef _WIN32
	for (int i = 0; i < 10 && !tuberia; i++) {
		wchar_t nombre[64];
		swprintf(nombre, 64, L"\\\\.\\pipe\\discord-ipc-%d", i);
		HANDLE h = CreateFileW(nombre, GENERIC_READ | GENERIC_WRITE, 0, nullptr, OPEN_EXISTING, 0, nullptr);
		if (h != INVALID_HANDLE_VALUE) tuberia = h;
	}
#else
	const char *bases[] = {getenv("XDG_RUNTIME_DIR"), getenv("TMPDIR"), getenv("TMP"), getenv("TEMP"), "/tmp"};
	const char *subs[] = {"", "app/com.discordapp.Discord/", "snap.discord/", ".flatpak/com.discordapp.Discord/xdg-run/"};
	for (const char *b : bases) {
		if (!b || sock >= 0) continue;
		for (const char *s : subs) {
			for (int i = 0; i < 10 && sock < 0; i++) {
				std::string ruta = std::string(b) + "/" + s + "discord-ipc-" + std::to_string(i);
				int fd = ::socket(AF_UNIX, SOCK_STREAM, 0);
				if (fd < 0) continue;
				sockaddr_un dir{};
				dir.sun_family = AF_UNIX;
				strncpy(dir.sun_path, ruta.c_str(), sizeof(dir.sun_path) - 1);
				if (::connect(fd, (sockaddr *)&dir, sizeof(dir)) == 0) {
					timeval t{3, 0};
					setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &t, sizeof(t));
					sock = fd;
				} else {
					::close(fd);
				}
			}
		}
	}
#endif
	if (!conectado()) {
		err = "Discord no está abierto en este equipo.";
		return false;
	}
	std::string id = id_aplicacion.utf8().get_data();
	if (!enviar(0, "{\"v\":1,\"client_id\":\"" + id + "\"}")) return false;
	std::string resp;
	if (!recibir(resp)) return false;   // READY
	return true;
}

bool DiscordIPC::actividad(const String &json_actividad) {
	if (!conectado()) return false;
	std::string act = json_actividad.utf8().get_data();
	if (act.empty()) act = "null";
#ifdef _WIN32
	int pid = (int)GetCurrentProcessId();
#else
	int pid = (int)getpid();
#endif
	std::string msg = "{\"cmd\":\"SET_ACTIVITY\",\"args\":{\"pid\":" + std::to_string(pid) + ",\"activity\":" + act +
		"},\"nonce\":\"" + std::to_string(++nonce) + "\"}";
	if (!enviar(1, msg)) return false;
	std::string resp;
	if (!recibir(resp)) return false;
	if (resp.find("\"evt\":\"ERROR\"") != std::string::npos) {
		err = "Discord no aceptó la actividad: " + resp;
		return false;
	}
	return true;
}

void DiscordIPC::_bind_methods() {
	ClassDB::bind_method(D_METHOD("conectar", "id_aplicacion"), &DiscordIPC::conectar);
	ClassDB::bind_method(D_METHOD("actividad", "json_actividad"), &DiscordIPC::actividad);
	ClassDB::bind_method(D_METHOD("cerrar"), &DiscordIPC::cerrar);
	ClassDB::bind_method(D_METHOD("conectado"), &DiscordIPC::conectado);
	ClassDB::bind_method(D_METHOD("error"), &DiscordIPC::error);
}
