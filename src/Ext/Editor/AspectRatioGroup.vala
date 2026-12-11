[GtkTemplate (ui = "/org/gnome/gthumb/ui/aspect-ratio-group.ui")]
public class Gth.AspectRatioGroup : Adw.PreferencesGroup {
	public signal void changed (bool after_rotation);

	public float ratio { get; set; default = 0; }

	public new string description { get { return get_ratio_description (); } }

	public bool show_title {
		set {
			title = value ? _("Aspect Ratio") : "";
		}
	}

	public float custom_ratio {
		get {
			return float.parse (entry.text);
		}
		set {
			entry.text = RATIO_FORMAT.printf (value);
		}
	}

	public new void activate (Gtk.Window window, Gth.Image original, string? state = "none") {
		ratios = {};
		descriptions = {};
		states = {};
		uint pos = 0;

		ratios += 0;
		descriptions += C_("Aspect Ratio", "Disabled");
		ratio_list.insert (new_ratio_row (C_("Aspect Ratio", "Disabled"), "none"), (int) pos);
		pos++;

		var display = window.root.get_display ();
		var monitors = display.get_monitors ();
		var n_monitors = monitors.get_n_items ();
		for (var i = 0; i < n_monitors; i++) {
			var monitor = monitors.get_item (i) as Gdk.Monitor;
			var geometry = monitor.geometry;
			ratios += (float) geometry.width / geometry.height;
			descriptions += C_("Aspect Ratio", "Screen");
			var _description = "%u:%u".printf ((uint) geometry.width, (uint) geometry.height);
			ratio_list.insert (new_ratio_row (C_("Aspect Ratio", "Screen"), "screen %d".printf (i), _description), (int) pos);
			pos++;
		}

		ratios += (float) original.width / original.height;
		descriptions += C_("Aspect Ratio", "Image");
		ratio_list.insert (new_ratio_row (C_("Aspect Ratio", "Image"), "image", "%u:%u".printf (original.width, original.height)), (int) pos);
		image_pos = pos;
		pos++;

		ratios += 1;
		descriptions += C_("Aspect Ratio", "Square");
		ratio_list.insert (new_ratio_row (C_("Aspect Ratio", "Square"), "square", "1:1"), (int) pos);
		pos++;

		fixed_ratios = pos;

		var ratio_names = new Gtk.StringList (null);
		foreach (var other in OTHER_RATIOS) {
			var name = "%d:%d".printf ((int) other.width, (int) other.height);
			ratio_names.append (name);
			ratios += (float) (other.width / other.height);
			descriptions += name;
			states += "other " + name;
		}

		ratio_names.append (C_("Aspect Ratio", "A4"));
		ratios += (float) (1.0 / Math.sqrt (2));
		descriptions += C_("Aspect Ratio", "A4");
		states += "other A4";

		ratio_names.append (_("Other…"));
		ratios += 0.0f;

		other_list.model = ratio_names;

		rotated.sensitive = false;

		if (state != null) {
			set_state (state);
		}

		// Signals

		entry.icon_release.connect (() => {
			entry.visible = false;
			entry.text = "";
			other_list.visible = true;
			other_list.selected = 0;
		});
		entry.activate.connect ((obj) => {
			set_other_ratio ();
			update_ratio ();
		});

		other_list.notify["selected"].connect ((obj, param) => {
			set_other_ratio ();
			var idx = update_ratio ();
			if (idx == entry_index ()) {
				if (!entry.visible) {
					other_list.visible = false;
					entry.visible = true;
					entry.grab_focus ();
				}
			}
		});
		rotated.notify["active"].connect (() => update_ratio (true));
	}

	public void disable_ratio () {
		action_group.activate_action ("aspect-ratio", new Variant.string ("0"));
	}

	public void set_image_ratio () {
		rotated.active = false;
		action_group.activate_action ("aspect-ratio", new Variant.string ("%u".printf (image_pos)));
	}

	public string get_state () {
		var state = new StringBuilder ();
		var idx = get_selected_ratio_index ();
		if (idx == entry_index ()) {
			state.append ("entry ");
			state.append (RATIO_FORMAT.printf (ratio));
		}
		else {
			state.append (states[idx]);
			if ((idx > 0) && rotated.active) {
				state.append (" rotated");
			}
		}
		return state.str;
	}

	public void set_state (string state) {
		var argv = state.split (" ");
		var arg_idx = 0;
		string action_state = null;
		var use_rotated = true;
		switch (argv[0]) {
		case "none", "image", "square":
			action_state = argv[0];
			break;
		case "screen":
			var ratio_idx = -1;
			arg_idx++;
			if (arg_idx < argv.length) {
				action_state = "screen " + argv[arg_idx];
				ratio_idx = Util.string_index (states, action_state);
			}
			if (ratio_idx < 0) {
				// Screen list can change, if the original screen was not found
				// use the first screen.
				action_state = "screen 0";
				ratio_idx = Util.string_index (states, action_state);
			}
			if (ratio_idx < 0) {
				action_state = null;
			}
			break;
		case "other":
			var ratio_idx = -1;
			arg_idx++;
			if (arg_idx < argv.length) {
				ratio_idx = Util.string_index (states, "other " + argv[arg_idx]);
			}
			if (ratio_idx >= fixed_ratios) {
				action_state = "other";
				other_list.selected = ratio_idx - fixed_ratios;
				other_list.visible = true;
				entry.visible = false;
			}
			break;
		case "entry":
			arg_idx++;
			if (arg_idx < argv.length) {
				unowned var custom_value = argv[arg_idx];
				var custom_ratio = 0f;
				if (float.try_parse (custom_value, out custom_ratio, null)) {
					entry.text = RATIO_FORMAT.printf (custom_ratio);
					action_state = "other";
					if (custom_ratio != 0) {
						// Select "Other"
						other_list.selected = entry_index () - fixed_ratios;
						other_list.visible = false;
						entry.visible = true;
						use_rotated = false;
					}
				}
			}
			break;
		}
		if (action_state == null) {
			// Syntax error.
			return;
		}
		arg_idx++;
		rotated.active = use_rotated && (arg_idx < argv.length) && (argv[arg_idx] == "rotated");
		action_group.activate_action ("aspect-ratio", new Variant.string (action_state));
	}

	uint entry_index () {
		return ratios.length - 1;
	}

	Gtk.Widget new_ratio_row (string name, string state, string? _description = null) {
		var row = new Adw.ActionRow ();
		var check_button = new Gtk.CheckButton ();
		check_button.action_name = "aspect-ratio-group.aspect-ratio";
		check_button.action_target = "%s".printf (state);
		row.add_prefix (check_button);
		if (_description != null) {
			var label = new Gtk.Label (_description);
			label.add_css_class ("dimmed");
			row.add_suffix (label);
		}
		row.set_title (name);
		row.activatable = true;
		row.activatable_widget = check_button;
		states += state;
		return row;
	}

	uint get_selected_ratio_index () {
		var ratio_state = action_group.get_action_state ("aspect-ratio");
		var value = ratio_state.get_string ();
		var idx = 0u;
		if (value == "other") {
			idx = other_list.selected + fixed_ratios;
		}
		else {
			var state_idx = Util.string_index (states, value);
			if (state_idx >= 0) {
				idx = (uint) state_idx;
			}
		}
		return idx;
	}

	uint update_ratio (bool after_rotation = false) {
		var new_ratio = 0f;
		var idx = get_selected_ratio_index ();
		if (idx == entry_index ()) {
			if (Strings.empty (entry.text)) {
				entry.text = RATIO_FORMAT.printf (ratio);
			}
			new_ratio = float.parse (entry.text);
		}
		else {
			new_ratio = ratios[idx];
		}
		if ((new_ratio > 0) && rotated.active) {
			new_ratio = 1f / new_ratio;
		}
		rotated.sensitive = (new_ratio != 0);
		ratio = new_ratio;
		_description = null;
		changed (after_rotation);
		return idx;
	}

	unowned string get_ratio_description () {
		if (_description == null) {
			var idx = get_selected_ratio_index ();
			if (idx == entry_index ()) {
				_description = RATIO_FORMAT.printf (ratio);
			}
			else {
				if (rotated.active) {
					if (idx >= fixed_ratios) {
						var other = OTHER_RATIOS[idx - fixed_ratios];
						_description = "%d:%d".printf ((int) other.height, (int) other.width);
					}
					else {
						_description = _("%s (Rotated)").printf (descriptions[idx]);
					}
				}
				else {
					_description = descriptions[idx];
				}
			}
		}
		return _description;
	}

	void set_other_ratio () {
		var local_action = action_group.lookup_action ("aspect-ratio") as SimpleAction;
		if (local_action != null) {
			local_action.set_state ("other");
		}
	}

	construct {
		action_group = new SimpleActionGroup ();

		var action = new SimpleAction.stateful ("aspect-ratio", VariantType.STRING, new Variant.string ("0"));
		action.activate.connect ((_action, param) => {
			_action.set_state (param.get_string ());
			update_ratio ();
		});
		action_group.add_action (action);

		insert_action_group ("aspect-ratio-group", action_group);
	}

	SimpleActionGroup action_group;
	float[] ratios;
	string[] descriptions;
	string[] states;
	uint fixed_ratios;
	uint image_pos;
	string _description = null;
	[GtkChild] unowned Gtk.ListBox ratio_list;
	[GtkChild] unowned Gtk.Entry entry;
	[GtkChild] unowned Adw.SwitchRow rotated;
	[GtkChild] unowned Gtk.DropDown other_list;
	const string RATIO_FORMAT = "%.3f";
}
