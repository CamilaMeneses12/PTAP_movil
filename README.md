# PTAP La Salada · App móvil de la Planta de Tratamiento de Agua Potable

[![CI](https://github.com/CamilaMeneses12/PTAP_movil/actions/workflows/ci.yml/badge.svg)](https://github.com/CamilaMeneses12/PTAP_movil/actions/workflows/ci.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Android](https://img.shields.io/badge/Plataforma-Android-3DDC84?logo=android&logoColor=white)](https://developer.android.com)
[![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%20%2B%20RLS-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com)

Proyecto formativo del **SENA – Centro de los Recursos Naturales Renovables La Salada (Regional
Antioquia)**, ficha **3312744**. La app reemplaza los formatos en papel y Excel que los operarios
de la PTAP diligencian cada día:

1. **DO-F-070** – Registro diario de análisis fisicoquímico del agua (agua cruda, filtrada,
   clorada y 9 puntos de control en la red).
2. **Medidores de agua** – Lecturas de 8 micromedidores y el macromedidor, consumo y agua no
   registrada (pérdidas).
3. **Caudal de la Quebrada La Seca** – Aforo por el método del flotador.

## Responsables

| Nombre | GitHub | Rama |
|---|---|---|
| Angie Camila Meneses Rojas | [@CamilaMeneses12](https://github.com/CamilaMeneses12) | `camila` |
| Juan José Perdomo | [@juanjoseperdomo-ADSO3312744](https://github.com/juanjoseperdomo-ADSO3312744) | `juan` |
| Karol Liceth Molina | [@km1856269-collab](https://github.com/km1856269-collab) | `karol` |

## Estructura del repositorio

```text
PTAP_movil/
├── .github/workflows/   # CI: análisis y pruebas de la app, compilación del backend
├── frontend/            # App móvil Flutter (Android)
│   ├── lib/             #   core · data · domain · presentation (arquitectura limpia)
│   ├── test/            #   pruebas automatizadas (flutter test)
│   ├── android/         #   proyecto Android (video de bienvenida nativo, íconos)
│   └── assets/          #   modelo del lector de medidores y datos históricos del Excel
├── backend/             # API del Asistente PTAP (NestJS + PostgreSQL) y servidor MCP
├── database/            # Supabase: esquema, migraciones e importación de los Excel
├── docs/                # Documentación: API, guía de Supabase, reporte de importación
├── formatos/            # Excel originales (DO-F-070 y cálculo de caudal)
└── entrenamiento/       # Entrenamiento del modelo que lee los micromedidores (Python)
```

## Funciones principales

- **Calidad del agua (DO-F-070)** con validación de la Resolución 2115 de 2007 (pH, turbidez,
  color, cloro residual) y alertas cuando un valor sale de rango.
- **Medidores**: lectura manual o con la cámara (modelo propio de TensorFlow Lite), balance
  hídrico y porcentaje de pérdida.
- **Caudal**: aforo por flotador con factor K y gráfica con el histórico de la quebrada.
- **Sin internet**: todo se guarda en el celular y se sube a Supabase al volver la señal.
- **Asistente PTAP**: chat con IA (Groq) que conoce los rangos y los registros del usuario.
- **Reportes** en PDF y Excel con el formato oficial, para compartir.
- **Roles**: operario, administrador y consultor SIGA, con permisos en la app y en la base (RLS).
- **Modo claro y oscuro** por usuario.

## Cómo ejecutar

### App móvil

```powershell
cd frontend
copy .env.example .env      # y ponga SUPABASE_URL y SUPABASE_ANON_KEY (ver docs/GUIA_SUPABASE.md)
flutter pub get
flutter analyze
flutter test
flutter run                 # con el celular Android conectado
```

Sin Supabase configurado, la app funciona en **modo local** con los registros reales del Excel
(`frontend/assets/datos/historico_excel.json`).

Para compilar el APK que se instala en los celulares de la planta (firmado con la clave del
proyecto), ver [docs/FIRMA_ANDROID.md](docs/FIRMA_ANDROID.md).

### Base de datos (Supabase)

Ver [docs/GUIA_SUPABASE.md](docs/GUIA_SUPABASE.md): esquema, migraciones e importación de los
datos de `formatos/` en el orden correcto.

### Backend (opcional: servidor MCP)

Ver [docs/API_ASISTENTE_PTAP.md](docs/API_ASISTENTE_PTAP.md).

## Ramas

| Rama | Uso |
|---|---|
| `main` | Versión estable: lo que se instala en los celulares. |
| `develop` | Integración: aquí se unen los cambios antes de pasar a `main`. |
| `camila`, `juan`, `karol` | Trabajo de cada responsable. Se integra a `develop` con un pull request. |

Cada cambio se sube a la rama propia, se abre un pull request hacia `develop` y, cuando las
pruebas pasan (CI en verde), se une. De `develop` a `main` cuando hay una versión estable.
