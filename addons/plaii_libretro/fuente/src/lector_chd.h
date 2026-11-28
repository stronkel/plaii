// Plaii · lector de discos para rcheevos: CHD con libchdr; el resto, con el lector por defecto.
#pragma once
extern "C" {
#include "rc_hash.h"
}
void plaii_lector_discos(rc_hash_cdreader_t *lector);
