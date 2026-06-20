"""
UPeU Fidelidad — Django OAuth2 Authorization Server
Universidad Peruana Unión — DTI / PJG SYSTEM CORP
"""
import os
from datetime import timedelta
from pathlib import Path
from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent.parent
load_dotenv(BASE_DIR / '.env')

SECRET_KEY = os.environ.get('DJANGO_SECRET_KEY', 'dev-insecure-secret-key-CHANGE-IN-PROD-xyz123')

DEBUG = os.environ.get('DJANGO_DEBUG', 'true').lower() == 'true'

ALLOWED_HOSTS = os.environ.get('DJANGO_ALLOWED_HOSTS', '*').split(',')

CSRF_TRUSTED_ORIGINS = os.environ.get(
    'DJANGO_CSRF_TRUSTED_ORIGINS',
    'http://localhost:39080,http://127.0.0.1:39080,http://localhost:39800'
).split(',')

INSTALLED_APPS = [
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',

    'rest_framework',
    'corsheaders',
    'oauth2_provider',

    'apps.accounts',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'whitenoise.middleware.WhiteNoiseMiddleware',
    'corsheaders.middleware.CorsMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
    'oauth2_provider.middleware.OAuth2TokenMiddleware',
]

ROOT_URLCONF = 'config.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [BASE_DIR / 'templates'],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

WSGI_APPLICATION = 'config.wsgi.application'

# ── Base de datos ────────────────────────────────────────────
DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': os.environ.get('DB_NAME', 'upeu_fidelidad_oauth'),
        'USER': os.environ.get('DB_USER', 'fidelidad_user'),
        'PASSWORD': os.environ.get('DB_PASSWORD', 'fidelidad_pass_dev'),
        'HOST': os.environ.get('DB_HOST', 'postgres'),
        'PORT': os.environ.get('DB_PORT', '5432'),
    }
}

# -- Cache local para desarrollo --
# No usamos Redis para cache ni sesiones por defecto. Esto evita que una
# introspeccion antigua deje claims de usuario desfasados durante pruebas.
CACHES = {
    'default': {
        'BACKEND': os.environ.get('DJANGO_CACHE_BACKEND', 'django.core.cache.backends.locmem.LocMemCache'),
        'LOCATION': os.environ.get('DJANGO_CACHE_LOCATION', 'upeu-fidelidad-oauth'),
    }
}
SESSION_ENGINE = 'django.contrib.sessions.backends.db'

AUTH_USER_MODEL = 'accounts.UpeuUser'

AUTH_PASSWORD_VALIDATORS = [
    {'NAME': 'django.contrib.auth.password_validation.UserAttributeSimilarityValidator'},
    {'NAME': 'django.contrib.auth.password_validation.MinimumLengthValidator', 'OPTIONS': {'min_length': 8}},
    {'NAME': 'django.contrib.auth.password_validation.CommonPasswordValidator'},
    {'NAME': 'django.contrib.auth.password_validation.NumericPasswordValidator'},
]

LANGUAGE_CODE = 'es-pe'
TIME_ZONE = 'America/Lima'
USE_I18N = True
USE_TZ = True

STATIC_URL = 'static/'
STATIC_ROOT = BASE_DIR / 'staticfiles'
STATICFILES_STORAGE = 'whitenoise.storage.CompressedManifestStaticFilesStorage'

DEFAULT_AUTO_FIELD = 'django.db.models.BigAutoField'

# ── CORS ────────────────────────────────────────────────────
CORS_ALLOWED_ORIGINS = os.environ.get(
    'CORS_ORIGIN', 'http://localhost:39080'
).split(',') if os.environ.get('CORS_ORIGIN', '*') != '*' else []
CORS_ALLOW_ALL_ORIGINS = os.environ.get('CORS_ORIGIN', '*') == '*'
CORS_ALLOW_CREDENTIALS = True

# ── Django REST Framework ───────────────────────────────────
REST_FRAMEWORK = {
    'DEFAULT_AUTHENTICATION_CLASSES': [
        'oauth2_provider.contrib.rest_framework.OAuth2Authentication',
    ],
    'DEFAULT_PERMISSION_CLASSES': [
        'rest_framework.permissions.IsAuthenticated',
    ],
    'DEFAULT_THROTTLE_CLASSES': [
        'rest_framework.throttling.AnonRateThrottle',
        'rest_framework.throttling.UserRateThrottle',
    ],
    'DEFAULT_THROTTLE_RATES': {
        'anon': '30/minute',
        'user': '120/minute',
    },
}

# ── django-oauth-toolkit ──────────────────────────────────────
OAUTH2_PROVIDER = {
    'ACCESS_TOKEN_EXPIRE_SECONDS': int(os.environ.get('OAUTH_ACCESS_TOKEN_TTL', 3600)),
    'REFRESH_TOKEN_EXPIRE_SECONDS': int(os.environ.get('OAUTH_REFRESH_TOKEN_TTL', 60 * 60 * 24 * 14)),
    'ROTATE_REFRESH_TOKEN': True,
    'SCOPES': {
        'read': 'Lectura de datos del usuario',
        'write': 'Escritura de datos del usuario',
        'introspection': 'Validación de tokens (uso interno de Laravel)',
    },
    'DEFAULT_SCOPES': ['read', 'write'],
    'PKCE_REQUIRED': True,
    'OAUTH2_VALIDATOR_CLASS': 'apps.accounts.validators.UpeuOAuth2Validator',
    'OIDC_ENABLED': False,
    # Habilita Resource Owner Password Credentials para el cliente público
    # 'flutter-fidelidad-app' (la app móvil hace login con usuario/clave
    # directamente contra Django, sin navegador intermedio).
    'GRANT_TYPES': [
        'authorization_code',
        'refresh_token',
        'password',
    ],
}

LOGIN_URL = '/o/login/'

# Asegura que la carpeta de logs exista antes de que el handler de
# archivo la use (defensivo: en Docker el entrypoint también la crea,
# pero esto evita fallos si se ejecuta manage.py fuera de ese flujo,
# p.ej. en checks locales o CI).
(BASE_DIR / 'logs').mkdir(parents=True, exist_ok=True)

# ── Logging ───────────────────────────────────────────────────
LOGGING = {
    'version': 1,
    'disable_existing_loggers': False,
    'handlers': {
        'console': {'class': 'logging.StreamHandler'},
        'file': {
            'class': 'logging.handlers.RotatingFileHandler',
            'filename': BASE_DIR / 'logs' / 'django.log',
            'maxBytes': 10 * 1024 * 1024,
            'backupCount': 5,
        },
    },
    'root': {'handlers': ['console', 'file'], 'level': 'INFO'},
}

SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')
