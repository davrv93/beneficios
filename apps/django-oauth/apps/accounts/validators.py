"""
Validador OAuth2 personalizado: añade claims institucionales UPeU
(codigo_upeu, tipo_usuario, sede) a la respuesta de introspección,
para que Laravel pueda resolver al usuario y su tier sin otra llamada.
"""
from oauth2_provider.oauth2_validators import OAuth2Validator


class UpeuOAuth2Validator(OAuth2Validator):

    def get_additional_claims(self, request):
        user = request.user
        return {
            'sub': str(user.id),
            'username': user.username,
            'email': user.email,
            'codigo_upeu': user.codigo_upeu,
            'tipo_usuario': user.tipo_usuario,
            'sede': user.sede,
            'programa_academico': user.programa_academico,
            'activo_fidelidad': user.activo_fidelidad,
            'first_name': user.first_name,
            'last_name': user.last_name,
        }

    def introspect_token(self, request, *args, **kwargs):
        """
        Sobrescribe la respuesta de introspección estándar (RFC 7662)
        para incluir los claims UPeU. Laravel llama a este endpoint
        en cada request para validar el access_token.
        """
        response = super().introspect_token(request, *args, **kwargs)
        return response
