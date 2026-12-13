public class Gth.FileData : Object {
	public File file;
	public FileInfo info;
	public GenericList<FileData> children;
	public IterableList<FileData> visible_children;
	public ChildrenState children_state { get; set; }

	public FileData (File _file, FileInfo? _info = null) {
		file = _file;
		info = (_info != null) ? _info : new FileInfo ();
		children = null;
		visible_children = null;
		children_state = ChildrenState.NONE;
	}

	public FileData.copy (FileData other) {
		this (other.file.dup (), other.info.dup ());
	}

	public FileData.for_file (File file, string mime_type) {
		this (file);
		unowned var static_mime_type = Strings.get_static (mime_type);
		info.set_attribute_string (FileAttribute.STANDARD_CONTENT_TYPE, static_mime_type);
		info.set_attribute_string (FileAttribute.STANDARD_FAST_CONTENT_TYPE, static_mime_type);
	}

	public FileData.for_uri (string uri, string mime_type) {
		this.for_file (File.new_for_uri (uri), mime_type);
	}

	public FileData.for_rename (FileData other, File new_file) throws Error {
		this (new_file, other.info.dup ());
		if (!new_file.equal (other.file)) {
			var basename = Util.get_parse_basename (new_file);
			rename_from_display_name (basename);
		}
	}

	public static uint hash (FileData file_data) {
		return file_data.file.hash ();
	}

	public static bool equal (FileData file1, FileData file2) {
		return (file1 == file2) || file1.file.equal (file2.file);
	}

	public void set_file (File _file) {
		if (_file == file) {
			return;
		}
		file = _file;
		sort_key = null;
	}

	const string[] LOADER_ATTRIBUTES = {
		FileAttribute.STANDARD_CONTENT_TYPE,
		FileAttribute.STANDARD_FAST_CONTENT_TYPE,
		PrivateAttribute.LOADED_IMAGE_COLOR_PROFILE,
	};

	public void update_info (FileInfo _info, bool preserve_loader_attributes = true) {
		if (_info == info) {
			return;
		}
		var old_info = info;
		info = _info;
		if (preserve_loader_attributes) {
			// Keep the attributes added by ImageLoader if not included in the new info.
			foreach (unowned var attr in LOADER_ATTRIBUTES) {
				if (!info.has_attribute (attr)
					&& old_info.has_attribute (attr))
				{
					unowned var value = old_info.get_attribute_string (attr);
					info.set_attribute_string (attr, value);
				}
			}
		}
		info_changed ();
	}

	string sort_key = null;

	public unowned string get_filename_sort_key () {
		if (sort_key == null) {
			var name = info.get_display_name ();
			sort_key = (name != null) ? name.collate_key_for_filename () : "";
		}
		return sort_key;
	}

	public signal void children_changed ();

	public signal void emblems_changed ();

	public virtual signal void info_changed () {
		// Invalidate cached data.
		mtime = null;
		btime = null;
		dtime = null;
		ctime = null;
		embedded_otime = null;
		embedded_title = null;
		embedded_description = null;
		embedded_place = null;
		embedded_rating = -1;
		icon_name = null;
		info.set_attribute_string ("Private::File::ContentType", Util.format_content_type (get_content_type ()));
	}

	Gth.DateTime ctime = null;

	public unowned Gth.DateTime get_file_changed_time () {
		if (ctime == null) {
			ctime = new Gth.DateTime ();
			var time = Files.get_changed_date_time (info);
			if (time != null) {
				ctime.set_from_gdatetime (time);
			}
			else {
				ctime.clear ();
			}
		}
		return ctime;
	}

	Gth.DateTime mtime = null;

	public unowned Gth.DateTime get_modification_time () {
		if (mtime == null) {
			mtime = new Gth.DateTime ();
			var time = info.get_modification_date_time ();
			if (time != null)
				mtime.set_from_gdatetime (time);
			else
				mtime.clear ();
		}
		return mtime;
	}

	Gth.DateTime btime = null;

	public unowned Gth.DateTime get_creation_time () {
		if (btime == null) {
			btime = new Gth.DateTime ();
			var time = info.get_creation_date_time ();
			if (time != null)
				btime.set_from_gdatetime (time);
			else
				btime.clear ();
		}
		return btime;
	}

	const string[] DIGITALIZATION_TIME_TAGS = {
		"Exif::Photo::DateTimeOriginal",
		"Xmp::exif::DateTimeOriginal",
		"Exif::Photo::DateTimeDigitized",
		"Xmp::exif::DateTimeDigitized",
		"Xmp::xmp::CreateDate",
		"Xmp::photoshop::DateCreated",
		"Xmp::xmp::ModifyDate",
		"Xmp::xmp::MetadataDate"
	};

	Gth.DateTime dtime = null;

	public unowned Gth.DateTime get_digitalization_time () {
		if (dtime == null) {
			dtime = new Gth.DateTime ();
			foreach (unowned var tag in DIGITALIZATION_TIME_TAGS) {
				var metadata = info.get_attribute_object (tag) as Gth.Metadata;
				if (metadata == null)
					continue;
				if (dtime.set_from_exif_date (metadata.raw))
					break;
			}
		}
		return dtime;
	}

	Gth.DateTime embedded_otime = null;

	public unowned Gth.DateTime get_embedded_original_time () {
		if (embedded_otime == null) {
			embedded_otime = new Gth.DateTime ();
			var metadata = info.get_attribute_object ("Photo::DateTimeOriginal") as Gth.Metadata;
			if (metadata != null) {
				var time = DateTime.get_from_exif_date (metadata.raw);
				if (time != null)
					embedded_otime.copy (time);
				else
					embedded_otime.clear ();
			}
		}
		return embedded_otime;
	}

	string embedded_title = null;

	public unowned string get_embedded_title () {
		if (embedded_title == null) {
			var metadata = info.get_attribute_object ("Metadata::Title") as Gth.Metadata;
			if (metadata != null) {
				embedded_title = metadata.formatted;
			}
		}
		return embedded_title;
	}

	string embedded_description = null;

	public unowned string get_embedded_description () {
		if (embedded_description == null) {
			var metadata = info.get_attribute_object ("Metadata::Description") as Gth.Metadata;
			if (metadata != null) {
				embedded_description = metadata.formatted;
			}
		}
		return embedded_description;
	}

	string embedded_place = null;

	public unowned string? get_embedded_place () {
		if (embedded_place == null) {
			var metadata = info.get_attribute_object ("Metadata::Place") as Gth.Metadata;
			if (metadata != null) {
				embedded_place = metadata.formatted;
			}
		}
		return embedded_place;
	}

	int embedded_rating = -1;

	public int get_embedded_rating () {
		if (embedded_rating == -1) {
			var metadata = info.get_attribute_object ("Metadata::Rating") as Gth.Metadata;
			if (metadata != null) {
				int value;
				if (int.try_parse (metadata.raw, out value, null, 10)) {
					embedded_rating = value;
				}
			}
			if (embedded_rating == -1) {
				embedded_rating = 0;
			}
		}
		return embedded_rating;
	}

	public bool has_attribute (string id_list) {
		var id = Util.get_first_available_attribute (info, id_list);
		return id != null;
	}

	public inline string? get_attribute_as_string (string id_list) {
		return Util.get_attribute_as_string (info, id_list);
	}

	public bool is_readable () {
		return info.get_attribute_boolean (FileAttribute.ACCESS_CAN_READ);
	}

	public bool is_writable () {
		return info.get_attribute_boolean (FileAttribute.ACCESS_CAN_WRITE);
	}

	public void set_content_type (string type) {
		info.set_attribute_string (FileAttribute.STANDARD_CONTENT_TYPE, type);
		info.set_attribute_string ("Private::File::ContentType", Util.format_content_type (type));
	}

	public unowned string get_content_type () {
		return Util.get_content_type (file, info);
	}

	public void set_etag (string? etag) {
		if (etag != null) {
			info.set_attribute_string (FileAttribute.ETAG_VALUE, etag);
		}
		else {
			info.remove_attribute (FileAttribute.ETAG_VALUE);
		}
	}

	public unowned string? get_etag () {
		if (info.has_attribute (FileAttribute.ETAG_VALUE)) {
			return info.get_attribute_string (FileAttribute.ETAG_VALUE);
		}
		else {
			return null;
		}
	}

	public void rename_from_display_name (string basename) throws Error {
		var new_file = file.get_parent ().get_child_for_display_name (basename);
		set_file (new_file);
		info.set_display_name (basename);
		info.set_edit_name (basename);

		var extension = Util.get_extension (basename);
		if (extension != null) {
			unowned var content_type = app.get_content_type_from_extension (extension);
			if (content_type != null) {
				set_content_type (content_type);
			}
		}
	}

	public Gth.Image? thumbnail_image = null;

	public Gdk.Paintable? thumbnail_texture { get; set; default = null; }

	public uint thumbnail_size { get; set; default = 0; }

	public void set_thumbnail (Gth.Image image, uint cache_size) {
		thumbnail_image = image;
		thumbnail_size = cache_size;
		thumbnail_texture = thumbnail_image.get_texture ();
		thumbnail_state = ThumbnailState.LOADED;
	}

	public void remove_thumbnail () {
		thumbnail_image = null;
		thumbnail_texture = null;
		thumbnail_state = ThumbnailState.ICON;
	}

	public bool has_thumbnail () {
		return thumbnail_state != ThumbnailState.ICON;
	}

	public ThumbnailState thumbnail_state { get; set; default = ThumbnailState.ICON; }

	public void set_thumbnail_loading () {
		thumbnail_state = ThumbnailState.LOADING;
	}

	public void set_thumbnail_broken () {
		thumbnail_state = ThumbnailState.BROKEN;
	}

	public GenericList<FileData> get_children_model () {
		if (children == null) {
			children = new GenericList<FileData>();
		}
		return children;
	}

	unowned string icon_name = null;

	public Icon get_symbolic_icon () {
		if (info.has_attribute (FileAttribute.STANDARD_SYMBOLIC_ICON)) {
			return info.get_symbolic_icon () as Icon;
		}
		if (icon_name == null) {
			icon_name = "text-x-generic-symbolic";
			if (Util.content_type_is_image (get_content_type ())) {
				icon_name = Strings.get_static ("image-x-generic-symbolic");
			}
			else if (Util.content_type_is_video (get_content_type ())) {
				icon_name = Strings.get_static ("video-x-generic-symbolic");
			}
			else if (Util.content_type_is_audio (get_content_type ())) {
				icon_name = Strings.get_static ("audio-x-generic-symbolic");
			}
		}
		return Util.get_themed_icon (icon_name) as Icon;
	}

	public unowned string? get_sort_name (string? default_value) {
		if (!info.has_attribute ("sort::type")) {
			return default_value;
		}
		return info.get_attribute_string ("sort::type");
	}

	public bool get_inverse_order (bool default_value) {
		if (!info.has_attribute ("sort::inverse")) {
			return default_value;
		}
		return info.get_attribute_boolean ("sort::inverse");
	}

	public unowned string? get_sort_attributes () {
		if (info.has_attribute ("sort::type")) {
			var sort_name = info.get_attribute_string ("sort::type");
			if (sort_name != null) {
				var sort_info = app.get_sorter_by_id (sort_name);
				if (sort_info != null) {
					if (!Strings.empty (sort_info.required_attributes)) {
						return sort_info.required_attributes;
					}
				}
			}
		}
		return null;
	}

	public uint get_position () {
		if (!info.has_attribute ("Private::Position")) {
			return 0;
		}
		return info.get_attribute_uint32 ("Private::Position");
	}

	public void set_position (uint position) {
		info.set_attribute_uint32 ("Private::Position", position);
	}

	public void set_is_modified (bool value) {
		info.set_attribute_boolean (PrivateAttribute.LOADED_IMAGE_IS_MODIFIED, value);
	}

	public bool get_is_modified () {
		return info.has_attribute (PrivateAttribute.LOADED_IMAGE_IS_MODIFIED)
			&& info.get_attribute_boolean (PrivateAttribute.LOADED_IMAGE_IS_MODIFIED);
	}

	public bool get_attribute_boolean (string attr_id) {
		return info.has_attribute (attr_id)
			&& info.get_attribute_boolean (attr_id);
	}

	public string get_display_name () {
		if (info.has_attribute (FileAttribute.STANDARD_DISPLAY_NAME)) {
			return info.get_display_name ();
		}
		else {
			return file.get_uri ();
		}
	}
}

public enum Gth.ChildrenState {
	NONE,
	LOADING,
	LOADED,
}
