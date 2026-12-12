public class Gth.ActionArea : Gtk.Box {
	construct {
		orientation = Gtk.Orientation.HORIZONTAL;
		spacing = 12;
		halign = Gtk.Align.CENTER;
		homogeneous = true;
		add_css_class ("toolbar");
		add_css_class ("action-area");
	}
}
