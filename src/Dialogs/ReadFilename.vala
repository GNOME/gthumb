public class Gth.ReadFilename : Object {
	public string default_value;
	public bool check_extension;
	public bool check_exists;
	public bool with_generator;
	public File folder;
	public bool select_folder;

	public ReadFilename (string _title, string? _save_label = null) {
		default_value = null;
		check_extension = false;
		check_exists = false;
		folder = null;
		select_folder = false;
		title = _title;
		save_label = _save_label;
	}

	public async File read_file (Gtk.Window? parent, Job job) throws Error {
		callback = read_file.callback;
		dialog = new FilenameDialog (title, default_value);
		dialog.check_extension = check_extension;
		dialog.check_exists = check_exists;
		dialog.set_generator (with_generator);
		dialog.set_folder (folder, select_folder);
		if (save_label != null) {
			dialog.save_button.label = save_label;
		}
		dialog.saved.connect (() => {
			result_file = dialog.get_file ();
			dialog.close ();
		});
		dialog.closed.connect (() => {
			if (callback != null) {
				Idle.add ((owned) callback);
				callback = null;
			}
		});
		cancelled_event = job.cancellable.cancelled.connect (() => {
			dialog.close ();
		});
		job.opens_dialog ();
		dialog.present (parent);
		Util.after_timeout (200, () => Util.select_filename_without_ext (dialog.entry));
		yield;
		job.dialog_closed ();
		if (cancelled_event != 0) {
			job.cancellable.disconnect (cancelled_event);
			cancelled_event = 0;
		}
		if (result_file == null) {
			throw new IOError.CANCELLED ("Cancelled");
		}
		return result_file;
	}

	public async string read_basename (Gtk.Window? parent, Job job) throws Error {
		callback = read_basename.callback;
		dialog = new FilenameDialog (title, default_value);
		dialog.check_extension = check_extension;
		dialog.check_exists = check_exists;
		dialog.set_generator (with_generator);
		dialog.set_folder (folder, select_folder);
		if (save_label != null) {
			dialog.save_button.label = save_label;
		}
		dialog.saved.connect (() => {
			result_name = dialog.get_basename ();
			dialog.close ();
		});
		dialog.closed.connect (() => {
			if (callback != null) {
				Idle.add ((owned) callback);
				callback = null;
			}
		});
		cancelled_event = job.cancellable.cancelled.connect (() => {
			dialog.close ();
		});
		job.opens_dialog ();
		dialog.present (parent);
		Util.after_timeout (200, () => Util.select_filename_without_ext (dialog.entry));
		yield;
		job.dialog_closed ();
		if (cancelled_event != 0) {
			job.cancellable.disconnect (cancelled_event);
			cancelled_event = 0;
		}
		if (result_name == null) {
			throw new IOError.CANCELLED ("Cancelled");
		}
		return result_name;
	}

	SourceFunc callback = null;
	FilenameDialog dialog = null;
	ulong cancelled_event = 0;
	string result_name = null;
	File result_file = null;
	string title;
	string save_label;
}


[GtkTemplate (ui = "/org/gnome/gthumb/ui/filename-dialog.ui")]
class Gth.FilenameDialog : Adw.Dialog {
	public signal void saved ();

	public bool check_extension;
	public bool check_exists;

	public FilenameDialog (string _title, string? default_value = null) {
		title = _title;
		if (default_value != null) {
			entry.text = default_value;
		}
	}

	public void set_generator (bool _with_generator) {
		with_generator = _with_generator;
		generator_button.visible = with_generator;
	}

	public void set_folder (File? _folder, bool _select_folder) {
		folder = _folder;
		select_folder = (folder != null) && _select_folder;
		select_file_button.visible = select_folder;
		Util.enable_action (action_group, "select-folder", select_folder);
	}

	public unowned string get_basename () {
		return entry.text;
	}

	public File? get_file () {
		return file;
	}

	File check_file (string basename) throws Error {
		if (folder == null) {
			throw new IOError.FAILED ("No folder selected");
		}
		return folder.get_child_for_display_name (basename);
	}

	void on_select_folder () {
		var chooser = new Gtk.FileDialog ();
		chooser.title = title;
		chooser.accept_label = save_button.label;
		chooser.initial_folder = folder;
		chooser.filters = get_file_filters_for_saving ();
		chooser.initial_name = entry.text;
		chooser.save.begin (null, null, (_obj, res) => {
			try {
				file = chooser.save.end (res);
				folder = file.get_parent ();
				entry.text = file.get_basename ();

				check_filename (entry.text);
				saved ();
			}
			catch (Error error) {
				show_error (error);
			}
		});
	}

	[GtkCallback]
	void on_generator_clicked (Gtk.Button button) {
		try {
			entry.text = get_unused_filename (entry.text);
			entry.grab_focus ();
			Util.select_filename_without_ext (entry);
		}
		catch (Error error) {
			show_error (error);
		}
	}

	[GtkCallback]
	void on_save_clicked (Gtk.Button button) {
		unowned var value = get_basename ();
		try {
			if (Strings.empty (value)) {
				throw new IOError.FAILED (_("Enter a value"));
			}
			check_filename (value);
			file = check_file (value);
			saved ();
		}
		catch (Error error) {
			show_error (error);
		}
	}

	void show_error (Error error) {
		toast_overlay.dismiss_all ();
		var toast = Util.new_toast_for_error (error);
		if (toast != null) {
			toast_overlay.add_toast (toast);
		}
	}

	bool check_filename (string value) throws Error {
		if (check_extension) {
			Util.check_extension_for_saving (value);
		}
		if (check_exists && (folder != null)) {
			var destination = folder.get_child_for_display_name (value);
			if (destination.query_exists (null)) {
				throw new IOError.FAILED (_("Name already used"));
			}
		}
		return true;
	}

	string get_unused_filename (string value) throws Error {
		if (folder == null) {
			return value;
		}
		var tries = 0u;
		var destination = folder.get_child_for_display_name (value);
		while (destination.query_exists (null)) {
			tries++;
			if (tries >= MAX_RENAME_TRIES) {
				throw new IOError.FAILED ("Too many files");
			}
			destination = Util.get_duplicated (destination);
		}
		return destination.get_basename ();
	}

	ListStore get_file_filters_for_saving () {
		var filters = new ListStore (typeof (Gtk.FileFilter));

		// Images
		var filter = new Gtk.FileFilter ();
		filter.name = _("Images");
		foreach (unowned var content_type in app.savers.get_keys ()) {
			filter.add_mime_type (content_type);
		}
		filters.append (filter);

		// All Files
		filter = new Gtk.FileFilter ();
		filter.name = _("All Files");
		filter.add_pattern ("*");
		filters.append (filter);

		return filters;
	}

	construct {
		action_group = new SimpleActionGroup ();
		insert_action_group ("dialog", action_group);

		var action = new SimpleAction ("select-folder", null);
		action.activate.connect ((_action, param) => {
			on_select_folder ();
		});
		action_group.add_action (action);

		var shortcut = Gtk.ShortcutTrigger.parse_string ("<Ctrl>o");
		select_file_button.tooltip_text = shortcut.to_label (get_display ());

		folder = null;
		with_generator = false;
		select_folder = false;
		check_extension = false;
		check_exists = false;
		file = null;
	}

	SimpleActionGroup action_group;
	File folder;
	bool with_generator;
	bool select_folder;
	File file;

	[GtkChild] public unowned Adw.EntryRow entry;
	[GtkChild] public unowned Gtk.Button save_button;
	[GtkChild] unowned Gtk.Button generator_button;
	[GtkChild] unowned Gtk.Button select_file_button;
	[GtkChild] unowned Adw.ToastOverlay toast_overlay;
}
