extends RefCounted

# Hands a link to the phone's own share sheet and always copies it too.
# quiet: tests and the self-driving game must not open other apps.

static var quiet := false

static func _off() -> bool:
	return quiet or DisplayServer.get_name() == "headless"

# True when a share sheet opened. Else the link is only copied, and the game offers other ways.
static func send(words: String, url: String, title: String) -> bool:
	if _off():
		return false
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("""(function(w,u){
			var sheet=!!navigator.share&&navigator.maxTouchPoints>0;
			var ask=function(){if(!sheet)window.prompt('Copy this link',u)};
			if(navigator.clipboard)navigator.clipboard.writeText(u).catch(ask);else ask();
			if(sheet)navigator.share({text:w,url:u}).catch(function(){});
			return sheet?'sheet':'copy'})(%s,%s)""" % [JSON.stringify(words), JSON.stringify(url)], true)) == "sheet"
	DisplayServer.clipboard_set(url)
	if OS.has_feature("android") and Engine.has_singleton("AndroidRuntime"):
		var activity: Variant = Engine.get_singleton("AndroidRuntime").getActivity()
		var intents: Variant = JavaClassWrapper.wrap("android.content.Intent")
		if activity != null and intents != null:
			var out: Variant = intents.Intent()
			out.setAction("android.intent.action.SEND")
			out.putExtra("android.intent.extra.TEXT", words + " " + url)
			out.setType("text/plain")
			activity.startActivity(intents.createChooser(out, title))
			return true
	return false

static func whatsapp(words: String, url: String) -> void:
	if not _off():
		OS.shell_open("https://wa.me/?text=" + (words + " " + url).uri_encode())

static func email(subject: String, words: String, url: String) -> void:
	if not _off():
		OS.shell_open("mailto:?subject=%s&body=%s" % [subject.uri_encode(), (words + " " + url).uri_encode()])
