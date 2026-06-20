"""
Vistas del servicio de autenticación UPeU.

- introspect_view: endpoint de introspección RFC 7662 enriquecido con
  claims UPeU, consumido por Laravel en cada request autenticado.
- health: healthcheck para docker-compose.
- me: perfil del usuario autenticado (para pruebas rápidas / debug).
- register: alta de usuario UPeU (uso interno / seeders / pruebas).
"""
import json

from django.contrib.auth import get_user_model
from django.http import JsonResponse
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from oauth2_provider.models import AccessToken
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes, authentication_classes
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response

User = get_user_model()


def health(request):
    return JsonResponse({'status': 'ok', 'service': 'django-oauth', 'time': timezone.now().isoformat()})


@csrf_exempt
def introspect_view(request):
    """
    Endpoint de introspección de tokens (RFC 7662) consumido internamente
    por Laravel. Requiere autenticación básica del client confidencial
    (client_id/client_secret) que se configura en el panel de Django.

    POST /o/introspect/  body: token=<access_token>
    """
    if request.method != 'POST':
        return JsonResponse({'error': 'method_not_allowed'}, status=405)

    token_value = request.POST.get('token')
    if not token_value:
        return JsonResponse({'active': False}, status=200)

    try:
        token = AccessToken.objects.select_related('user', 'application').get(token=token_value)
    except AccessToken.DoesNotExist:
        return JsonResponse({'active': False}, status=200)

    if token.is_expired():
        return JsonResponse({'active': False}, status=200)

    user = token.user
    payload = {
        'active': True,
        'scope': token.scope,
        'client_id': token.application.client_id if token.application else None,
        'exp': int(token.expires.timestamp()) if token.expires else None,
        'sub': str(user.id) if user else None,
        'username': user.username if user else None,
        'email': user.email if user else None,
        'codigo_upeu': getattr(user, 'codigo_upeu', None),
        'tipo_usuario': getattr(user, 'tipo_usuario', None),
        'sede': getattr(user, 'sede', None),
        'programa_academico': getattr(user, 'programa_academico', None),
        'activo_fidelidad': bool(getattr(user, 'activo_fidelidad', True)),
        'first_name': user.first_name if user else None,
        'last_name': user.last_name if user else None,
    }
    return JsonResponse(payload, status=200)


@api_view(['GET'])
@permission_classes([IsAuthenticated])
def me(request):
    user = request.resource_owner if hasattr(request, 'resource_owner') else request.user
    return Response({
        'id': user.id,
        'username': user.username,
        'email': user.email,
        'codigo_upeu': user.codigo_upeu,
        'tipo_usuario': user.tipo_usuario,
        'sede': user.sede,
        'programa_academico': user.programa_academico,
        'activo_fidelidad': bool(user.activo_fidelidad),
        'first_name': user.first_name,
        'last_name': user.last_name,
    })


@csrf_exempt
@api_view(['POST'])
@permission_classes([AllowAny])
def register(request):
    """
    Registro simplificado de usuario UPeU. En producción esto debería
    delegarse al SSO institucional real; se deja aquí como vía directa
    para pruebas, seeders y entornos donde aún no hay SSO conectado.
    """
    data = request.data
    required = ['username', 'password', 'email', 'codigo_upeu']
    missing = [f for f in required if not data.get(f)]
    if missing:
        return Response({'error': f'Campos requeridos faltantes: {", ".join(missing)}'},
                         status=status.HTTP_400_BAD_REQUEST)

    if User.objects.filter(username=data['username']).exists():
        return Response({'error': 'El usuario ya existe'}, status=status.HTTP_409_CONFLICT)

    if User.objects.filter(codigo_upeu=data['codigo_upeu']).exists():
        return Response({'error': 'El código UPeU ya está registrado'}, status=status.HTTP_409_CONFLICT)

    user = User.objects.create_user(
        username=data['username'],
        email=data['email'],
        password=data['password'],
        codigo_upeu=data['codigo_upeu'],
        tipo_usuario=data.get('tipo_usuario', 'estudiante'),
        sede=data.get('sede', 'Lima'),
        programa_academico=data.get('programa_academico', ''),
        first_name=data.get('first_name', ''),
        last_name=data.get('last_name', ''),
    )
    return Response({
        'id': user.id,
        'username': user.username,
        'codigo_upeu': user.codigo_upeu,
        'message': 'Usuario creado correctamente',
    }, status=status.HTTP_201_CREATED)
