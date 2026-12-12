[GtkTemplate (ui = "/org/gnome/gthumb/ui/images-preferences.ui")]
public class Gth.ImagesPreferences : Adw.NavigationPage {
	construct {
		settings = new GLib.Settings (GTHUMB_IMAGES_SCHEMA);
		constructing = true;
		scroll_action.selected = get_action_index (settings.get_enum (PREF_IMAGE_SCROLL_ACTION));
		default_zoom.selected = get_zoom_index (settings.get_enum (PREF_IMAGE_DEFAULT_ZOOM_TYPE));
		constructing = false;
	}

	[GtkCallback]
	void on_scroll_action_selected (Object obj, ParamSpec param) {
		if (constructing) {
			return;
		}
		var idx = scroll_action.selected;
		settings.set_enum (PREF_IMAGE_SCROLL_ACTION, ACTION[idx]);
	}

	[GtkCallback]
	void on_zoom_selected (Object obj, ParamSpec param) {
		if (constructing) {
			return;
		}
		var idx = default_zoom.selected;
		settings.set_enum (PREF_IMAGE_DEFAULT_ZOOM_TYPE, ZOOM_TYPE[idx]);
	}

	uint get_action_index (ScrollAction value) {
		uint idx = 0;
		foreach (unowned var item in ACTION) {
			if (value == item) {
				return idx;
			}
			idx++;
		}
		return 0;
	}

	uint get_zoom_index (ZoomType value) {
		uint idx = 0;
		foreach (unowned var item in ZOOM_TYPE) {
			if (value == item) {
				return idx;
			}
			idx++;
		}
		return 0;
	}

	[GtkChild] unowned Adw.ComboRow scroll_action;
	[GtkChild] unowned Adw.ComboRow default_zoom;
	GLib.Settings settings;
	bool constructing;

	const ScrollAction[] ACTION = {
		ScrollAction.CHANGE_ZOOM,
		ScrollAction.CHANGE_FILE,
	};

	const ZoomType[] ZOOM_TYPE = {
		ZoomType.KEEP_PREVIOUS,
		ZoomType.BEST_FIT,
		ZoomType.MAXIMIZE_IF_LARGER,
		ZoomType.MAXIMIZE,
		ZoomType.FILL_SPACE,
		ZoomType.MAXIMIZE_WIDTH,
		ZoomType.MAXIMIZE_HEIGHT,
		ZoomType.NATURAL_SIZE,
	};
}
