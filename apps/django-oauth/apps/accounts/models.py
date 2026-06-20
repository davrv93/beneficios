"""
Modelo de usuario UPeU: extiende AbstractUser agregando datos
institucionales necesarios para el motor de fidelidad (código de
estudiante/colaborador, sede, programa académico, tier de fidelidad).
"""
from django.contrib.auth.models import AbstractUser
from django.db import models


class UpeuUser(AbstractUser):
    class TipoUsuario(models.TextChoices):
        ESTUDIANTE = 'estudiante', 'Estudiante'
        EGRESADO = 'egresado', 'Egresado'
        COLABORADOR = 'colaborador', 'Colaborador'
        EXTERNO = 'externo', 'Externo'

    codigo_upeu = models.CharField(
        max_length=20, unique=True, null=True, blank=True,
        help_text='Código institucional UPeU (matrícula o legajo).'
    )
    tipo_usuario = models.CharField(
        max_length=20, choices=TipoUsuario.choices, default=TipoUsuario.ESTUDIANTE,
    )
    sede = models.CharField(max_length=100, blank=True, default='Lima')
    programa_academico = models.CharField(max_length=150, blank=True, default='')
    telefono = models.CharField(max_length=20, blank=True, default='')
    foto_url = models.URLField(blank=True, default='')
    activo_fidelidad = models.BooleanField(
        default=True,
        help_text='Si está inactivo, no puede acumular ni canjear puntos.'
    )
    creado_en = models.DateTimeField(auto_now_add=True)
    actualizado_en = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = 'oauth_upeu_users'
        verbose_name = 'Usuario UPeU'
        verbose_name_plural = 'Usuarios UPeU'

    def __str__(self):
        return f'{self.codigo_upeu or self.username} ({self.get_tipo_usuario_display()})'
