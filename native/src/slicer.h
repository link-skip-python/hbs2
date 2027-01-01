#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/plane.hpp>

namespace godot {

class G2Slicer : public RefCounted {
	GDCLASS(G2Slicer, RefCounted)

protected:
	static void _bind_methods();

public:
	static Dictionary slice(const Array &arrays, const Array &skin_xforms, const Plane &plane, bool bake_b);

	static PackedVector3Array posed_vertices(const Array &arrays, const Array &skin_xforms);
};

}
