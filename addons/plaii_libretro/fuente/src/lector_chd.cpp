#include "lector_chd.h"

#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

extern "C" {
#include "libchdr/cdrom.h"
#include "libchdr/chd.h"
}

namespace {

rc_hash_cdreader_t por_defecto{};

struct PistaChd {
	chd_file *chd = nullptr;
	uint32_t primer_frame_chd = 0;   // frame (de 2448 bytes) donde empiezan sus datos en el CHD
	uint32_t primer_sector = 0;      // sector absoluto (LBA) de la pista
	uint32_t frames = 0;
	uint32_t desfase = 0;            // bytes hasta los datos de usuario dentro del sector (0, 16 o 24)
	uint32_t tam_sector = 2352;
	uint32_t frames_por_hunk = 0;
	uint32_t hunk_cargado = (uint32_t)-1;
	std::vector<uint8_t> hunk;
	bool propio = true;              // false: es un handle del lector por defecto
	void *otro = nullptr;
};

bool es_chd(const char *ruta) {
	size_t n = strlen(ruta);
	return n > 4 && (strcmp(ruta + n - 4, ".chd") == 0 || strcmp(ruta + n - 4, ".CHD") == 0);
}

struct InfoPista {
	int numero;
	char tipo[32];
	int frames, pregap;
	char pgtipo[32];
};

std::vector<InfoPista> leer_pistas(chd_file *chd) {
	std::vector<InfoPista> res;
	char meta[256];
	for (uint32_t i = 0;; i++) {
		uint32_t largo = 0, etiqueta = 0;
		uint8_t banderas = 0;
		if (chd_get_metadata(chd, CDROM_TRACK_METADATA2_TAG, i, meta, sizeof(meta), &largo, &etiqueta, &banderas) != CHDERR_NONE) {
			// Formato antiguo (sin pregap)
			if (chd_get_metadata(chd, CDROM_TRACK_METADATA_TAG, i, meta, sizeof(meta), &largo, &etiqueta, &banderas) != CHDERR_NONE)
				break;
			InfoPista p{};
			char sub[32];
			if (sscanf(meta, CDROM_TRACK_METADATA_FORMAT, &p.numero, p.tipo, sub, &p.frames) == 4)
				res.push_back(p);
			continue;
		}
		InfoPista p{};
		char sub[32], pgsub[32];
		int postgap = 0;
		if (sscanf(meta, CDROM_TRACK_METADATA2_FORMAT, &p.numero, p.tipo, sub, &p.frames, &p.pregap, p.pgtipo, pgsub, &postgap) >= 4)
			res.push_back(p);
	}
	return res;
}

bool es_audio(const InfoPista &p) { return strcmp(p.tipo, "AUDIO") == 0; }

void *abrir(const char *ruta, uint32_t pista, const rc_hash_iterator *it) {
	if (!es_chd(ruta)) {
		void *h = por_defecto.open_track_iterator ? por_defecto.open_track_iterator(ruta, pista, it) : por_defecto.open_track(ruta, pista);
		if (!h) return nullptr;
		auto *w = new PistaChd();
		w->propio = false;
		w->otro = h;
		return w;
	}
	chd_file *chd = nullptr;
	if (chd_open(ruta, CHD_OPEN_READ, nullptr, &chd) != CHDERR_NONE) return nullptr;
	auto pistas = leer_pistas(chd);
	if (pistas.empty()) {
		chd_close(chd);
		return nullptr;
	}
	// Elegir la pista pedida (o la especial: primera de datos, última, la más grande).
	int elegida = -1;
	if (pista == RC_HASH_CDTRACK_FIRST_DATA) {
		for (size_t i = 0; i < pistas.size() && elegida < 0; i++)
			if (!es_audio(pistas[i])) elegida = (int)i;
	} else if (pista == RC_HASH_CDTRACK_LAST) {
		elegida = (int)pistas.size() - 1;
	} else if (pista == RC_HASH_CDTRACK_LARGEST) {
		elegida = 0;
		for (size_t i = 1; i < pistas.size(); i++)
			if (pistas[i].frames > pistas[elegida].frames) elegida = (int)i;
	} else {
		for (size_t i = 0; i < pistas.size(); i++)
			if ((uint32_t)pistas[i].numero == pista) elegida = (int)i;
	}
	if (elegida < 0) {
		chd_close(chd);
		return nullptr;
	}
	auto *p = new PistaChd();
	p->chd = chd;
	uint32_t frame_chd = 0, lba = 0;
	for (int i = 0; i < elegida; i++) {
		frame_chd += ((pistas[i].frames + CD_TRACK_PADDING - 1) / CD_TRACK_PADDING) * CD_TRACK_PADDING;
		lba += pistas[i].frames;
	}
	const InfoPista &t = pistas[elegida];
	// Si el pregap está dentro del CHD (PGTYPE «V…»), los datos empiezan tras él.
	uint32_t pregap = (t.pregap > 0 && t.pgtipo[0] == 'V') ? (uint32_t)t.pregap : 0;
	p->primer_frame_chd = frame_chd + pregap;
	p->primer_sector = lba + pregap;
	p->frames = t.frames - pregap;
	if (strcmp(t.tipo, "MODE1") == 0 || strcmp(t.tipo, "MODE1/2048") == 0) {
		p->desfase = 0;
	} else if (strncmp(t.tipo, "MODE1", 5) == 0) {
		p->desfase = 16;
	} else if (strncmp(t.tipo, "MODE2", 5) == 0) {
		p->desfase = strcmp(t.tipo, "MODE2_FORM1") == 0 || strcmp(t.tipo, "MODE2/2048") == 0 ? 0 : 24;
	} else {
		p->desfase = 0;
	}
	const chd_header *cab = chd_get_header(chd);
	p->frames_por_hunk = cab->hunkbytes / CD_FRAME_SIZE;
	p->hunk.resize(cab->hunkbytes);
	return p;
}

void *abrir_simple(const char *ruta, uint32_t pista) { return abrir(ruta, pista, nullptr); }

size_t leer(void *h, uint32_t sector, void *buffer, size_t pedidos) {
	auto *p = (PistaChd *)h;
	if (!p->propio) return por_defecto.read_sector(p->otro, sector, buffer, pedidos);
	size_t leidos = 0;
	uint8_t *dst = (uint8_t *)buffer;
	while (leidos < pedidos) {
		if (sector < p->primer_sector || sector - p->primer_sector >= p->frames) break;
		uint32_t frame = p->primer_frame_chd + (sector - p->primer_sector);
		uint32_t hunk = frame / p->frames_por_hunk;
		if (hunk != p->hunk_cargado) {
			if (chd_read(p->chd, hunk, p->hunk.data()) != CHDERR_NONE) break;
			p->hunk_cargado = hunk;
		}
		const uint8_t *datos = p->hunk.data() + (frame % p->frames_por_hunk) * CD_FRAME_SIZE + p->desfase;
		size_t util = (p->desfase == 0 && pedidos - leidos >= 2352) ? 2352 : 2048;
		size_t n = std::min(util, pedidos - leidos);
		memcpy(dst + leidos, datos, n);
		leidos += n;
		sector++;
	}
	return leidos;
}

void cerrar(void *h) {
	auto *p = (PistaChd *)h;
	if (!p->propio) {
		por_defecto.close_track(p->otro);
	} else if (p->chd) {
		chd_close(p->chd);
	}
	delete p;
}

uint32_t primer_sector(void *h) {
	auto *p = (PistaChd *)h;
	if (!p->propio) return por_defecto.first_track_sector(p->otro);
	return p->primer_sector;
}

} // namespace

void plaii_lector_discos(rc_hash_cdreader_t *lector) {
	rc_hash_get_default_cdreader(&por_defecto);
	lector->open_track = abrir_simple;
	lector->open_track_iterator = abrir;
	lector->read_sector = leer;
	lector->close_track = cerrar;
	lector->first_track_sector = primer_sector;
}
