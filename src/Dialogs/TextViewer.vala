public class Gth.TextViewer : Object {
	public async void view_text (Gtk.Window parent, string text, Job job) throws Error {
		callback = view_text.callback;
		dialog = new TextViewerDialog (text);
		dialog.closed.connect (() => {
			if (callback != null) {
				Idle.add ((owned) callback);
				callback = null;
			}
		});
		if (job.cancellable != null) {
			cancelled_event = job.cancellable.cancelled.connect (() => {
				dialog.close ();
			});
		}
		job.opens_dialog ();
		dialog.present (parent);
		yield;
		job.dialog_closed ();
		if (cancelled_event != 0) {
			job.cancellable.disconnect (cancelled_event);
			cancelled_event = 0;
		}
	}

	SourceFunc callback = null;
	TextViewerDialog dialog = null;
	ulong cancelled_event = 0;
}

[GtkTemplate (ui = "/org/gnome/gthumb/ui/text-viewer-dialog.ui")]
class Gth.TextViewerDialog : Adw.Dialog {
	public TextViewerDialog (string text) {
		var valid_text = text.make_valid ();
		text_view.buffer.set_text (valid_text);
	}

	[GtkChild] private unowned Gtk.TextView text_view;
}
