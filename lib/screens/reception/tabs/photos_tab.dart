import 'package:flutter/material.dart';

import '../../../state/reception_form.dart';
import '../../../widgets/photo_collection.dart';

/// Pestaña Fotos: fotos del vehículo desde cámara o galería, cada una con su
/// comentario.
class PhotosTab extends StatelessWidget {
  const PhotosTab({super.key, required this.form});

  final ReceptionForm form;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        PhotoCollectionField(
          items: form.fotos,
          onChanged: form.notify,
          title: 'Fotos del vehículo',
          minPhotos: ReceptionForm.minFotos,
          maxPhotos: ReceptionForm.maxFotos,
          captionLabel: 'Novedades',
        ),
      ],
    );
  }
}
