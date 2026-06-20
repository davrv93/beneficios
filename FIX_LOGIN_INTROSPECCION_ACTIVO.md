# Fix login: activo_fidelidad falso aunque Django tiene usuarios activos

## Causa

Laravel estaba consultando `http://django-oauth:8000/o/introspect/`.
En Django esa ruta cae primero en `oauth2_provider.urls`, no en el
`introspect_view` personalizado de `apps.accounts.views`.

El endpoint estándar devuelve `active: true`, pero no incluye el claim
institucional `activo_fidelidad`. El middleware Laravel hacía:

```php
if (empty($claims['activo_fidelidad'])) { ... 403 ... }
```

Por eso cualquier token válido podía terminar como "cuenta inactiva".

## Cambios aplicados

- Nueva ruta Django: `POST /api/introspect/`.
- Laravel ahora usa `OAUTH_INTROSPECTION_URL=http://django-oauth:8000/api/introspect/`.
- `OAuthIntrospectionService` ya no usa `Cache::remember` ni Redis.
- `OAuthUpeuAuthenticate` normaliza `activo_fidelidad` y no bloquea si el claim viene ausente accidentalmente.
- Cache y sesión Laravel pasan a `file` en desarrollo.
- Cache Django pasa a `LocMemCache`; sesiones Django pasan a BD.
- React limpia tokens viejos antes de login y muestra el mensaje real del backend.

## Comandos recomendados

```bash
docker compose down --remove-orphans

for c in $(docker ps -aq --filter volume=upeu-fidelidad_laravel_vendor); do
  docker rm -f "$c"
done

docker volume rm upeu-fidelidad_laravel_vendor 2>/dev/null || true

docker compose build --no-cache laravel react django-oauth
docker compose up -d
```

Luego entra por:

```text
http://localhost:39080/login
```

Y en navegador una vez:

```js
localStorage.clear();
sessionStorage.clear();
location.reload();
```

## Diagnóstico rápido

```bash
TOKEN=$(curl -sS -X POST http://localhost:39080/api/auth/login \
  -H "Accept: application/json" \
  -H "Content-Type: application/json" \
  --data-binary '{"username":"jperez","password":"Upeu2026!"}' \
  | python3 -c "import sys,json; print(json.load(sys.stdin).get('access_token',''))")

curl -i http://localhost:39080/api/auth/me \
  -H "Authorization: Bearer $TOKEN"
```

Debe responder `200 OK`.
