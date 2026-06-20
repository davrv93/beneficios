"""
Seeder de usuarios UPeU + registro de la aplicación OAuth2 confidencial
que usará Laravel para introspección de tokens.

Uso:
  python manage.py seed_upeu_users
"""
import os
from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand
from oauth2_provider.models import Application

User = get_user_model()

DEMO_USERS = [
    dict(username='jperez', email='jperez@upeu.edu.pe', codigo_upeu='2021100123',
         tipo_usuario='estudiante', sede='Lima', programa_academico='Ingeniería de Sistemas',
         first_name='Juan', last_name='Pérez Quispe'),
    dict(username='mgarcia', email='mgarcia@upeu.edu.pe', codigo_upeu='2020087654',
         tipo_usuario='estudiante', sede='Lima', programa_academico='Administración y Negocios Internacionales',
         first_name='María', last_name='García Mamani'),
    dict(username='lrodriguez', email='lrodriguez@upeu.edu.pe', codigo_upeu='2019054321',
         tipo_usuario='egresado', sede='Juliaca', programa_academico='Contabilidad',
         first_name='Luis', last_name='Rodríguez Huanca'),
    dict(username='acondori', email='acondori@upeu.edu.pe', codigo_upeu='C-00456',
         tipo_usuario='colaborador', sede='Lima', programa_academico='',
         first_name='Ana', last_name='Condori Flores'),
    dict(username='admin_fidelidad', email='admin.fidelidad@upeu.edu.pe', codigo_upeu='C-00001',
         tipo_usuario='colaborador', sede='Lima', programa_academico='',
         first_name='Administrador', last_name='Fidelidad UPeU'),
]


class Command(BaseCommand):
    help = 'Crea usuarios UPeU de demo y la aplicación OAuth2 confidencial para Laravel.'

    def handle(self, *args, **options):
        password = os.environ.get('SEED_DEFAULT_PASSWORD', 'Upeu2026!')

        for data in DEMO_USERS:
            user, created = User.objects.get_or_create(
                username=data['username'],
                defaults={**data, 'is_active': True}
            )
            if created:
                user.set_password(password)
                user.save()
                self.stdout.write(self.style.SUCCESS(f"  + Usuario creado: {user.username} ({user.codigo_upeu})"))
            else:
                self.stdout.write(f"  = Usuario ya existe: {user.username}")

        # Superusuario admin de Django
        if not User.objects.filter(username='superadmin').exists():
            su = User.objects.create_superuser(
                username='superadmin', email='superadmin@upeu.edu.pe', password=password,
                codigo_upeu='SUPERADMIN', tipo_usuario='colaborador', sede='Lima',
            )
            self.stdout.write(self.style.SUCCESS(f"  + Superusuario creado: {su.username} / clave: {password}"))

        # Aplicación OAuth2 confidencial para Laravel (introspección + auth code)
        client_id = os.environ.get('OAUTH_LARAVEL_CLIENT_ID', 'laravel-fidelidad-client')
        client_secret = os.environ.get('OAUTH_LARAVEL_CLIENT_SECRET', 'laravel-fidelidad-secret-dev-change-me')

        app, created = Application.objects.get_or_create(
            client_id=client_id,
            defaults=dict(
                name='Laravel Fidelidad API',
                client_type=Application.CLIENT_CONFIDENTIAL,
                authorization_grant_type=Application.GRANT_AUTHORIZATION_CODE,
                client_secret=client_secret,
                redirect_uris='http://localhost:39080/auth/callback http://localhost:39871/auth/callback',
                skip_authorization=False,
            )
        )
        if created:
            self.stdout.write(self.style.SUCCESS(f"  + Aplicación OAuth2 creada: {app.name}"))
            self.stdout.write(self.style.WARNING(
                f"    client_id={client_id}\n    client_secret={client_secret}\n"
                f"    (Configura estos valores en apps/laravel/.env -> OAUTH_CLIENT_ID / OAUTH_CLIENT_SECRET)"
            ))
        else:
            self.stdout.write(f"  = Aplicación OAuth2 ya existe: {app.name}")

        # Aplicación pública para password grant directo desde Flutter (ROPC)
        flutter_client_id = os.environ.get('OAUTH_FLUTTER_CLIENT_ID', 'flutter-fidelidad-app')
        flutter_app, created = Application.objects.get_or_create(
            client_id=flutter_client_id,
            defaults=dict(
                name='Flutter Fidelidad Mobile',
                client_type=Application.CLIENT_PUBLIC,
                authorization_grant_type=Application.GRANT_PASSWORD,
                redirect_uris='',
                skip_authorization=True,
            )
        )
        if created:
            self.stdout.write(self.style.SUCCESS(f"  + Aplicación OAuth2 (móvil) creada: {flutter_app.name}"))
            self.stdout.write(self.style.WARNING(f"    client_id={flutter_client_id} (público, grant_type=password)"))
        else:
            self.stdout.write(f"  = Aplicación OAuth2 (móvil) ya existe: {flutter_app.name}")

        self.stdout.write(self.style.SUCCESS('Seed de Django OAuth completado.'))
        self.stdout.write(f"Password por defecto para todos los usuarios demo: {password}")
