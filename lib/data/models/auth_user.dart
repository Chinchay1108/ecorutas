class AuthUser {
  final int id;
  final String dni;
  final String fullName;
  final String nombres;
  final String apellidos;
  final String email;
  final String telefono;
  final String? tipoPersonal;
  final bool isDriver;
  final String? licencia;
  final String? fotoUrl;
  final String? direccion;
  final double? latitud;
  final double? longitud;
  final int? zonaId;

  AuthUser({
    required this.id,
    required this.dni,
    required this.fullName,
    required this.nombres,
    required this.apellidos,
    required this.email,
    required this.telefono,
    this.tipoPersonal,
    this.isDriver = false,
    this.licencia,
    this.fotoUrl,
    this.direccion,
    this.latitud,
    this.longitud,
    this.zonaId,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as int? ?? 0,
      dni: json['dni'] as String? ?? '',
      fullName: json['nombre_completo'] as String? ?? '',
      nombres: json['nombres'] as String? ?? '',
      apellidos: json['apellidos'] as String? ?? '',
      email: json['email'] as String? ?? '',
      telefono: json['telefono'] as String? ?? '',
      tipoPersonal: json['tipo_personal'] as String?,
      isDriver: json['es_conductor'] as bool? ?? false,
      licencia: json['licencia'] as String?,
      fotoUrl: json['foto_url'] as String?,
      direccion: json['direccion'] as String?,
      latitud: (json['latitud'] as num?)?.toDouble() ?? (json['lat'] as num?)?.toDouble(),
      longitud: (json['longitud'] as num?)?.toDouble() ?? (json['lng'] as num?)?.toDouble(),
      zonaId: json['zona_id'] as int?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'dni': dni,
      'nombre_completo': fullName,
      'nombres': nombres,
      'apellidos': apellidos,
      'email': email,
      'telefono': telefono,
      'tipo_personal': tipoPersonal,
      'es_conductor': isDriver,
      'licencia': licencia,
      'foto_url': fotoUrl,
      'direccion': direccion,
      'latitud': latitud,
      'longitud': longitud,
      'zona_id': zonaId,
    };
  }
}

class AuthResponse {
  final bool success;
  final String message;
  final String token;
  final String accountType; // 'trabajador' o 'ciudadano'
  final bool isWorker;
  final bool canSwitchMode;
  final AuthUser user;

  AuthResponse({
    required this.success,
    required this.message,
    required this.token,
    required this.accountType,
    required this.isWorker,
    required this.canSwitchMode,
    required this.user,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      success: json['success'] as bool? ?? false,
      message: json['message'] as String? ?? '',
      token: json['token'] as String? ?? '',
      accountType: json['account_type'] as String? ?? 'ciudadano',
      isWorker: json['es_trabajador'] as bool? ?? false,
      canSwitchMode: json['puede_cambiar_modo'] as bool? ?? false,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>? ?? {}),
    );
  }
}
