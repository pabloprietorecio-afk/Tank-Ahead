shader_type spatial;
render_mode cull_back;

// El mismo suelo con el cauce de los ríos recortado (solo en los campos con río: recortar le
// quita al suelo una optimización de la tarjeta gráfica). Ver Water.cut_ground().
#define RIVER_CUT
#include "res://shaders/grid_ground.gdshaderinc"
