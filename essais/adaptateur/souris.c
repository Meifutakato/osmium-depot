// Souris virtuelle pour les essais : lit « x y » sur l'entrée, y place le pointeur.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wayland-client.h>
#include "vp.h"
static struct zwlr_virtual_pointer_manager_v1 *g;
static void ajout(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) {
    if (!strcmp(i, zwlr_virtual_pointer_manager_v1_interface.name)) g = wl_registry_bind(r, n, &zwlr_virtual_pointer_manager_v1_interface, 1);
}
static void retrait(void *d, struct wl_registry *r, uint32_t n) {}
static const struct wl_registry_listener ecoute = { ajout, retrait };
int main(int c, char **a) {
    struct wl_display *e = wl_display_connect(NULL);
    if (!e || c < 3) return 1;
    wl_registry_add_listener(wl_display_get_registry(e), &ecoute, NULL);
    wl_display_roundtrip(e);
    if (!g) { puts("pas de pointeur virtuel"); return 1; }
    struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(g, NULL);
    unsigned x, y, t = 0;
    while (scanf("%u %u", &x, &y) == 2) {
        zwlr_virtual_pointer_v1_motion_absolute(p, t += 10, x, y, atoi(a[1]), atoi(a[2]));
        zwlr_virtual_pointer_v1_frame(p);
        wl_display_roundtrip(e);
    }
    return 0;
}
