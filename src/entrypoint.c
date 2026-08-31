void R_init_mantra_extendr(void *dll);
void register_extendr_panic_hook(void);

void R_init_mantra(void *dll) {
    register_extendr_panic_hook();
    R_init_mantra_extendr(dll);
}

