# Pruebas de seguridad de la base de datos

Comprueban las reglas de acceso (RLS) del esquema de Supabase en un PostgreSQL normal,
simulando usuarios operario, consultor SIGA y administrador. **No se ejecutan en Supabase**:
use una base de datos de prueba vacía.

Orden de carga en una base nueva (por ejemplo, en el contenedor del backend):

1. `00_simular_supabase.sql`: crea lo mínimo de Supabase (roles, `auth.users`, `auth.uid()`).
2. `../schema.sql` y todas las migraciones de `../`, en el orden de `docs/GUIA_SUPABASE.md`.
3. `10_pruebas_seguridad.sql`: imprime una línea `OK` o `MAL` por prueba.

```sh
createdb prueba_ptap
psql -d prueba_ptap -f 00_simular_supabase.sql -f ../schema.sql   # ...y las migraciones
psql -d prueba_ptap -f 10_pruebas_seguridad.sql 2>&1 | grep -E "OK|MAL"
dropdb prueba_ptap
```

Resultado esperado: todas las líneas en `OK`.
