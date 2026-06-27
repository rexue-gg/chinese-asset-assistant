class_name Glossary
extends RefCounted

# ── GD术语保护 / 还原 ──
# 用于翻译前将术语替换为占位符，翻译后还原

var _terms: PackedStringArray = []
var _placeholders: Dictionary = {}  # term → placeholder
var _reverse: Dictionary = {}       # placeholder → term


func _init(terms: PackedStringArray) -> void:
	_terms = terms
	for i in terms.size():
		var term := terms[i]
		var placeholder := "@@G%d@@" % i
		_placeholders[term] = placeholder
		_reverse[placeholder] = term


# 保护：将文本中的术语替换为占位符
func protect(text: String) -> String:
	var result := text
	for term in _terms:
		result = result.replace(term, _placeholders[term] as String)
	return result


# 还原：将占位符替换回术语原文
func restore(text: String) -> String:
	var result := text
	for placeholder in _reverse:
		result = result.replace(placeholder as String, _reverse[placeholder] as String)
	return result
