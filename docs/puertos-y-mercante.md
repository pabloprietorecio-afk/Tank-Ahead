# Puertos de campaña y mercante

El puerto de suministro (Norte de África) y El puerto artificial (Normandía) comparten un mercante atracado y un muelle de carga. El canal desemboca en el mar; las carreteras, vías, almacén y grúas permanecen en la explanada. Los cambios no sustituyen los barcos que navegan en las misiones de interceptación naval.

La silueta del nuevo carguero de bodegas se inspira en las fotografías del [SS Jeremiah O'Brien conservadas por el National Park Service](https://www.nps.gov/places/ss-jeremiah-o-brien.htm): casco largo, puente central compacto, una chimenea, escotillas y puntales de carga. Es un mercante genérico adaptado al espacio de juego, no una réplica ni una identificación histórica del buque de cada misión. La geometría, los colores y el desgaste se han recreado para el juego sin copiar archivos de la referencia.

- El mercante sigue teniendo 260 de resistencia y representa un solo objetivo. Su colisión respeta la sección de la proa. Al destruirlo desaparece su indicador y se escora antes de hundirse.
- Cada puerto conserva los cuatro objetivos principales y los tres puestos secundarios. El agua del puerto bloquea los tanques, pero no los proyectiles dirigidos al casco por encima de la superficie.

Prueba de integración desde el proyecto ya importado:

```sh
godot --headless res://tools/verify/merchant_port_check.tscn
godot --headless res://tools/verify/merchant_port_check.tscn -- --normandy
```

Con un renderizador activo, la variable `MERCHANT_SCREEN` opcional guarda una captura de la misma escena de campaña.
