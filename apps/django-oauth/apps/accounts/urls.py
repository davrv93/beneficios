from django.urls import path
from . import views

urlpatterns = [
    path('health/', views.health, name='health'),
    path('api/introspect/', views.introspect_view, name='api_introspect'),
    path('o/introspect/', views.introspect_view, name='introspect'),
    path('api/me/', views.me, name='me'),
    path('api/register/', views.register, name='register'),
]
