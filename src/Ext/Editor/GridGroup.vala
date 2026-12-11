[GtkTemplate (ui = "/org/gnome/gthumb/ui/grid-group.ui")]
public class Gth.GridGroup : Adw.PreferencesGroup {
	public signal void changed ();

	public GridType grid_type {
		get {
			var state = action_group.get_action_state ("grid-type");
			return GridType.from_state (state.get_string ());
		}
		set {
			Util.set_state (action_group, "grid-type", new Variant.string (value.to_state ()));
		}
	}

	public uint grid_step {
		get {
			return _grid_step;
		}
		set {
			_grid_step = value;
			custom_step.text = "%u".printf (_grid_step);
		}
	}

	construct {
		action_group = new SimpleActionGroup ();
		var action = new SimpleAction.stateful ("grid-type", VariantType.STRING, new Variant.string (GridType.NONE.to_state ()));
		action.activate.connect ((_action, param) => {
			grid_type = GridType.from_state (param.get_string ());
		});
		action_group.add_action (action);
		insert_action_group ("grid_group", action_group);

		_grid_step = DEFAULT_GRID_STEP;

		grid_list.append (new_grid_type_row (GridType.NONE, _("None")));
		grid_list.append (new_grid_type_row (GridType.RULE_OF_THIRDS, _("Rule of Thirds")));
		grid_list.append (new_grid_type_row (GridType.GOLDEN_RATIO, _("Golden Ratio")));
		grid_list.append (new_grid_type_row (GridType.CENTER_LINES, _("Center Lines")));
		var custom_row = new_grid_type_row (GridType.UNIFORM, _("Uniform"));
		var box = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
		custom_step = new Gtk.Entry ();
		custom_step.valign = Gtk.Align.CENTER;
		custom_step.width_chars = 5;
		custom_step.activate.connect (() => {
			uint new_step = 0;
			if (uint.try_parse (custom_step.text, out new_step, null, 10)) {
				grid_step = new_step;
				if (grid_type != GridType.UNIFORM) {
					grid_type = GridType.UNIFORM;
				}
			}
		});
		box.append (custom_step);
		custom_row.add_suffix (box);
		grid_list.append (custom_row);
	}

	Adw.ActionRow new_grid_type_row (GridType _grid_type, string name) {
		var row = new Adw.ActionRow ();
		var check_button = new Gtk.CheckButton ();
		check_button.action_name = "grid_group.grid-type";
		check_button.action_target = _grid_type.to_state ();
		row.add_prefix (check_button);
		row.set_title (name);
		row.activatable = true;
		row.activatable_widget = check_button;
		return row;
	}

	uint _grid_step;
	SimpleActionGroup action_group;
	Gtk.Entry custom_step;
	[GtkChild] unowned Gtk.ListBox grid_list;

	const uint DEFAULT_GRID_STEP = 100; // pixel
}
