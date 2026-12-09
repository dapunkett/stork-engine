package funkin.backend.assets;

import lime.graphics.Image;
import lime.media.AudioBuffer;
import lime.text.Font;
import lime.utils.Bytes;
import lime.utils.AssetLibrary as LimeAssetLibrary;
import openfl.utils.AssetLibrary;
import openfl.utils.Assets;

using StringTools;

/**
 * Base game asset library for builds where the assets are packed inside the
 * application bundle (Android APK) instead of sitting in a real `./assets`
 * folder next to the executable.
 *
 * On Windows/Linux/macOS the base library is a `ModsFolderLibrary` that scans
 * the disk with `sys.FileSystem`, which can't see inside an APK, so every
 * directory listing (`songs/`, `languages/`, ...) came back empty and the game
 * crashed in `FreeplayState` / showed raw translation keys.
 *
 * This class keeps the exact same contract:
 * - `getFiles`/`getFolders` return the direct children of a folder, computed
 *   from the embedded asset manifest (cached),
 * - `exists`/`getText`/`getImage`/... are served by the embedded `default`
 *   library, with Windows-like case insensitivity so mods and charts that
 *   were authored on Windows keep working.
 */
class EmbeddedAssetsLibrary extends AssetLibrary implements IModsAssetLibrary
{
	public var basePath:String = "./assets";
	public var modName:String = "assets";
	public var libName:String = "assets";
	public var prefix:String = "assets/";
	public var _parsedAsset:String = null;

	/** The embedded (`default`) library that actually holds the bytes. */
	var base:LimeAssetLibrary;

	/** lowercased asset id -> manifest asset id */
	var idsByLower:Map<String, String> = null;
	/** "folder<TAB>folders" -> direct children names */
	var childrenCache:Map<String, Array<String>> = new Map();

	public function new(?base:LimeAssetLibrary)
	{
		super();
		this.base = base != null ? base : Assets.getLibrary("default");
	}

	function toString():String
	{
		return '(EmbeddedAssetsLibrary: $modName)';
	}

	// ---------------------------------------------------------------------
	// Manifest
	// ---------------------------------------------------------------------

	function ids():Map<String, String>
	{
		if (idsByLower == null)
		{
			idsByLower = new Map();
			// `list(null)` returns every id the embedded library knows about
			for (id in base.list(null))
			{
				if (id == null || !id.startsWith(prefix)) continue;
				idsByLower.set(id.toLowerCase(), id);
			}
		}
		return idsByLower;
	}

	/** The manifest id as it is actually spelled (correct casing). */
	inline function realId(id:String):String
	{
		if (id == null) return null;
		var found = ids().get(id.toLowerCase());
		return found != null ? found : id;
	}

	function childrenOf(dir:String, folders:Bool):Array<String>
	{
		var key = dir + Std.string(folders);
		var cached = childrenCache.get(key);
		if (cached != null) return cached;

		var result:Array<String> = [];
		var seen:Map<String, Bool> = new Map();
		var dirLower = dir.toLowerCase();

		for (real in ids())
		{
			var lower = real.toLowerCase();
			if (!lower.startsWith(dirLower)) continue;

			// `dir` and `dirLower` have the same length, so this stays aligned
			// with the manifest casing
			var rest = real.substr(dir.length);
			if (rest.length == 0) continue;

			var slash = rest.indexOf("/");
			var isFolder = slash != -1;
			if (isFolder != folders) continue;

			var name = isFolder ? rest.substr(0, slash) : rest;
			if (name.length == 0 || seen.exists(name)) continue;

			seen.set(name, true);
			result.push(name);
		}

		// directory listings are alphabetically ordered everywhere else
		result.sort(Reflect.compare);

		childrenCache.set(key, result);
		return result;
	}

	// ---------------------------------------------------------------------
	// IModsAssetLibrary - folder listing
	// ---------------------------------------------------------------------

	public function getFiles(folder:String):Array<String>
		return __getFiles(folder, false);

	public function getFolders(folder:String):Array<String>
		return __getFiles(folder, true);

	public function __getFiles(folder:String, folders:Bool = false):Array<String>
	{
		if (!folder.endsWith("/")) folder += "/";
		if (!__parseAsset(folder)) return [];
		return childrenOf('assets/$_parsedAsset', folders);
	}

	private function getAssetPath():String
		return '$basePath/$_parsedAsset';

	private function __parseAsset(asset:String):Bool
	{
		if (!asset.startsWith(prefix)) return false;
		_parsedAsset = asset.substr(prefix.length);

		if (ModsFolder.useLibFile)
		{
			var file = new haxe.io.Path(_parsedAsset);
			if (file.file.startsWith("LIB_"))
			{
				var library = file.file.substr(4);
				if (library != modName) return false;

				_parsedAsset = file.dir + "." + file.ext;
			}
		}
		return true;
	}

	private function __isCacheValid(cache:Map<String, Dynamic>, asset:String, isLocalCache:Bool = false):Bool
	{
		// packed assets can never change while the game is running
		return cache.exists(realId(asset)) && cache[realId(asset)] != null;
	}

	// ---------------------------------------------------------------------
	// AssetLibrary - reads are delegated to the embedded library
	// ---------------------------------------------------------------------

	public override function exists(asset:String, type:String):Bool
	{
		if (!__parseAsset(asset)) return false;
		return ids().exists(('assets/$_parsedAsset').toLowerCase());
	}

	public override function getAsset(id:String, type:String):Dynamic
		return base.getAsset(realId(id), type);

	public override function getAudioBuffer(id:String):AudioBuffer
		return base.getAudioBuffer(realId(id));

	public override function getBytes(id:String):Bytes
		return base.getBytes(realId(id));

	public override function getFont(id:String):Font
		return base.getFont(realId(id));

	public override function getImage(id:String):Image
		return base.getImage(realId(id));

	public override function getPath(id:String):String
		return base.getPath(realId(id));

	public override function getText(id:String):String
		return base.getText(realId(id));

	public override function isLocal(id:String, type:String):Bool
		return ids().exists(realId(id).toLowerCase());

	public override function list(type:String):Array<String>
	{
		var result:Array<String> = [];
		for (id in ids())
			if (type == null || base.exists(id, type)) result.push(id);
		return result;
	}

	/**
	 * Never unload - `base` is the shared `default` library used by the rest
	 * of the game.
	 */
	public override function unload():Void {}
}
