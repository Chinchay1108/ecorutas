class WorkerIncident {
  final dynamic id;
  final String tipo;
  final String descripcion;
  final String hora;
  final double? lat;
  final double? lng;
  final String estado;

  // Propiedades compatibles con el feed de bitácora de App.tsx
  final String author;
  final String text;
  final String time;
  final String tag;
  final String? route;
  final bool photo;
  final String? photoPath;
  final String status;
  final bool critical;
  final bool resolved;
  final String type;

  WorkerIncident({
    required this.id,
    String? tipo,
    String? descripcion,
    String? hora,
    this.lat,
    this.lng,
    this.estado = 'Registrado',
    this.author = 'Carlos Ruiz',
    String? text,
    String? time,
    String? tag,
    this.route,
    this.photo = false,
    this.photoPath,
    String? status,
    this.critical = false,
    this.resolved = false,
    this.type = 'worker',
  })  : tipo = tipo ?? tag ?? 'Novedad General',
        descripcion = descripcion ?? text ?? '',
        hora = hora ?? time ?? 'Hace un momento',
        text = text ?? descripcion ?? '',
        time = time ?? hora ?? 'Hace un momento',
        tag = tag ?? tipo ?? 'Novedad General',
        status = status ?? estado;

  factory WorkerIncident.fromJson(Map<String, dynamic> json) {
    return WorkerIncident(
      id: json['id'] ?? '',
      tipo: json['tipo']?.toString() ?? json['tag']?.toString() ?? 'Novedad General',
      descripcion: json['descripcion']?.toString() ?? json['text']?.toString() ?? '',
      hora: json['hora']?.toString() ?? json['time']?.toString() ?? '',
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      estado: json['estado']?.toString() ?? json['status']?.toString() ?? 'Registrado',
      author: json['author']?.toString() ?? json['autor_nombre']?.toString() ?? 'Personal en Ruta',
      text: json['text']?.toString() ?? json['descripcion']?.toString() ?? '',
      time: json['time']?.toString() ?? json['hora']?.toString() ?? '',
      tag: json['tag']?.toString() ?? json['tipo']?.toString() ?? 'Novedad General',
      route: json['route']?.toString(),
      photo: json['photo'] == true || json['photo_url'] != null,
      photoPath: json['photo_path']?.toString() ?? json['photo_url']?.toString(),
      status: json['status']?.toString() ?? json['estado']?.toString() ?? 'en_revision',
      critical: json['critical'] == true,
      resolved: json['resolved'] == true,
      type: json['type']?.toString() ?? 'worker',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tipo': tipo,
      'descripcion': descripcion,
      'hora': hora,
      'lat': lat,
      'lng': lng,
      'estado': estado,
      'author': author,
      'text': text,
      'time': time,
      'tag': tag,
      'route': route,
      'photo': photo,
      'photo_path': photoPath,
      'status': status,
      'critical': critical,
      'resolved': resolved,
      'type': type,
    };
  }
}
