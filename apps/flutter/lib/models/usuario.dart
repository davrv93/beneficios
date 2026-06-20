class UsuarioFidelidad {
  final int id;
  final String codigoUpeu;
  final String username;
  final String email;
  final String nombres;
  final String apellidos;
  final String tipoUsuario;
  final String sede;
  final bool esAdminFidelidad;

  UsuarioFidelidad({
    required this.id,
    required this.codigoUpeu,
    required this.username,
    required this.email,
    required this.nombres,
    required this.apellidos,
    required this.tipoUsuario,
    required this.sede,
    required this.esAdminFidelidad,
  });

  factory UsuarioFidelidad.fromJson(Map<String, dynamic> json) {
    return UsuarioFidelidad(
      id: json['id'],
      codigoUpeu: json['codigo_upeu'] ?? '',
      username: json['username'] ?? '',
      email: json['email'] ?? '',
      nombres: json['nombres'] ?? '',
      apellidos: json['apellidos'] ?? '',
      tipoUsuario: json['tipo_usuario'] ?? 'estudiante',
      sede: json['sede'] ?? '',
      esAdminFidelidad: json['es_admin_fidelidad'] ?? false,
    );
  }

  String get nombreCompleto => '$nombres $apellidos'.trim();
}
