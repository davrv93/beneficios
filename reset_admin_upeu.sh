#!/usr/bin/env bash
set -euo pipefail

echo "== Detectando servicios Docker =="

DC="sudo docker compose"

DJANGO_SERVICE="$($DC ps --services | grep -E '^(django-oauth|django|oauth|identity)$' | head -1 || true)"
POSTGRES_SERVICE="$($DC ps --services | grep -E '^(postgres|db|database)$' | head -1 || true)"

if [ -z "$DJANGO_SERVICE" ]; then
  echo "ERROR: no encontré servicio Django OAuth."
  echo "Servicios disponibles:"
  $DC ps --services
  exit 1
fi

echo "Django service: $DJANGO_SERVICE"
echo "Postgres service: ${POSTGRES_SERVICE:-NO DETECTADO}"

echo ""
echo "== Admins Django actuales =="
$DC exec -T "$DJANGO_SERVICE" python manage.py shell <<'PY'
from django.contrib.auth import get_user_model
User = get_user_model()

qs = User.objects.filter(is_superuser=True).order_by("id")
if not qs.exists():
    print("No hay superusuarios Django.")
else:
    for u in qs:
        print(f"id={u.id} username={u.username} email={u.email} active={u.is_active} staff={u.is_staff} superuser={u.is_superuser}")
PY

echo ""
read -rp "Username admin a usar [admin.upeu]: " ADMIN_USER
ADMIN_USER="${ADMIN_USER:-admin.upeu}"

read -rp "Email admin [admin.upeu@upeu.edu.pe]: " ADMIN_EMAIL
ADMIN_EMAIL="${ADMIN_EMAIL:-admin.upeu@upeu.edu.pe}"

read -rsp "Nueva contraseña: " ADMIN_PASS
echo ""
read -rsp "Repite contraseña: " ADMIN_PASS2
echo ""

if [ "$ADMIN_PASS" != "$ADMIN_PASS2" ]; then
  echo "ERROR: las contraseñas no coinciden."
  exit 1
fi

if [ ${#ADMIN_PASS} -lt 8 ]; then
  echo "ERROR: usa una contraseña de mínimo 8 caracteres."
  exit 1
fi

echo ""
echo "== Creando/reseteando admin Django =="

ADMIN_USER="$ADMIN_USER" ADMIN_EMAIL="$ADMIN_EMAIL" ADMIN_PASS="$ADMIN_PASS" \
$DC exec -T "$DJANGO_SERVICE" python manage.py shell <<'PY'
import os
from django.contrib.auth import get_user_model

User = get_user_model()

username = os.environ["ADMIN_USER"]
email = os.environ["ADMIN_EMAIL"]
password = os.environ["ADMIN_PASS"]

u, created = User.objects.get_or_create(username=username)
u.email = email
u.is_active = True
u.is_staff = True
u.is_superuser = True
u.set_password(password)
u.save()

print("OK")
print(f"id={u.id}")
print(f"username={u.username}")
print(f"email={u.email}")
print(f"created={created}")
print(f"active={u.is_active}")
print(f"staff={u.is_staff}")
print(f"superuser={u.is_superuser}")
PY

echo ""
echo "== Intentando sincronizar usuario local usuarios_fidelidad =="

if [ -n "$POSTGRES_SERVICE" ]; then
  ADMIN_USER="$ADMIN_USER" ADMIN_EMAIL="$ADMIN_EMAIL" $DC exec -T "$POSTGRES_SERVICE" bash -lc '
    DB="${POSTGRES_DB:-upeu_fidelidad}"
    USER="${POSTGRES_USER:-fidelidad_user}"

    psql -U "$USER" -d "$DB" -v ON_ERROR_STOP=0 <<SQL
DO \$\$
DECLARE
  v_exists INTEGER;
BEGIN
  SELECT COUNT(*) INTO v_exists
  FROM information_schema.tables
  WHERE table_name = '\''usuarios_fidelidad'\'';

  IF v_exists > 0 THEN
    INSERT INTO usuarios_fidelidad (
      username,
      email,
      nombres,
      apellidos,
      rol,
      estado,
      origen_identidad,
      created_at,
      updated_at
    )
    VALUES (
      '\''$ADMIN_USER'\'',
      '\''$ADMIN_EMAIL'\'',
      '\''Admin'\'',
      '\''UPeU'\'',
      '\''ADMIN'\'',
      '\''ACTIVO'\'',
      '\''manual_reset_admin'\'',
      NOW(),
      NOW()
    )
    ON CONFLICT DO NOTHING;

    UPDATE usuarios_fidelidad
    SET
      rol = '\''ADMIN'\'',
      estado = '\''ACTIVO'\'',
      email = '\''$ADMIN_EMAIL'\'',
      updated_at = NOW()
    WHERE username = '\''$ADMIN_USER'\'' OR email = '\''$ADMIN_EMAIL'\'';

    RAISE NOTICE '\''usuarios_fidelidad sincronizado'\'';
  ELSE
    RAISE NOTICE '\''tabla usuarios_fidelidad no existe, se omite'\'';
  END IF;
END
\$\$;
SQL
  ' || true
fi

echo ""
echo "== Limpieza Laravel si existe =="
$DC exec -T laravel php artisan optimize:clear 2>/dev/null || true
$DC restart laravel proxy react 2>/dev/null || true

echo ""
echo "LISTO."
echo "Usuario admin: $ADMIN_USER"
echo "Email: $ADMIN_EMAIL"
echo "Ahora prueba login en la web con la nueva contraseña."
