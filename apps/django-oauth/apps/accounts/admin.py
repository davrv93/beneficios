from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from .models import UpeuUser


@admin.register(UpeuUser)
class UpeuUserAdmin(UserAdmin):
    list_display = ('username', 'codigo_upeu', 'email', 'tipo_usuario', 'sede', 'activo_fidelidad', 'is_active')
    list_filter = ('tipo_usuario', 'sede', 'activo_fidelidad', 'is_active')
    search_fields = ('username', 'codigo_upeu', 'email', 'first_name', 'last_name')
    fieldsets = UserAdmin.fieldsets + (
        ('Datos institucionales UPeU', {
            'fields': ('codigo_upeu', 'tipo_usuario', 'sede', 'programa_academico',
                       'telefono', 'foto_url', 'activo_fidelidad')
        }),
    )
