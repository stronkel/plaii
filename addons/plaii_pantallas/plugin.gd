@tool
extends EditorPlugin
## Mete el plugin de Android (bin/plaii_pantallas-release.aar) en la exportación de Android.

var _exportar: ExportarPantallas


func _enter_tree() -> void:
	_exportar = ExportarPantallas.new()
	add_export_plugin(_exportar)


func _exit_tree() -> void:
	remove_export_plugin(_exportar)
	_exportar = null


class ExportarPantallas extends EditorExportPlugin:
	const AAR := "res://addons/plaii_pantallas/bin/plaii_pantallas-release.aar"

	func _get_name() -> String:
		return "PlaiiPantallas"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid and FileAccess.file_exists(AAR)

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["plaii_pantallas/bin/plaii_pantallas-release.aar"])

	func _get_android_dependencies(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["org.jetbrains.kotlin:kotlin-stdlib:2.1.0"])
