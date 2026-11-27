# Plaii — instrucciones para trabajar en este repo

Frontend de emulación con estética de consola, en Godot 4.7 (GDScript, renderer Compatibility).
Proyecto personal de Antonio; repo privado.

## Reglas

- Responder y comentar el código en español, al grano.
- El documento de arranque del proyecto (en el Project de claude.ai «Frontend Consola») manda:
  respetar las decisiones marcadas como tomadas y el alcance de la fase en curso (fase 1 · MVP).
  Las ideas nuevas van a la hoja de ruta, no al código del MVP.
- Nunca subir `config/dispositivo.json` (rutas y claves de API de cada dispositivo); está en `.gitignore`.
  Los ejemplos van en `config/dispositivo.example.json`, con valores de relleno.
- Identidad visual propia: nada de logos, iconos, sonidos ni nombres de Nintendo, Sony o de la app de iiSU.
  De iiSU solo se usa la API de iiDB, con la clave de cada usuario.
- iiDB: cuenta normal = 1 petición por segundo; no saltarse el espaciado de `medios.gd`.

## Probar sin abrir el editor

```sh
godot --headless --path . --import          # primera vez
godot --headless --path . res://test/x.tscn  # escena de prueba propia (no se sube)
```

Para probar descargas sin red, `dispositivo.json` admite `"servicios": {"iidb": "...", "steamgriddb": "..."}`
para apuntar a un servidor local que imite las APIs.

## Estructura

Ver README.md.
