import haxe.io.Bytes;
import haxe.io.BytesInput;
import js.Browser;
import js.Syntax;
import js.lib.ArrayBuffer;
import js.lib.DataView;
import js.lib.Promise;
import js.lib.Uint32Array;
import js.lib.Uint8Array;
import format.png.Reader;
import format.png.Tools;

/**
 * Loads PNGs as raw pixel data without going through a canvas, which is unreliable
 * in browsers with anti-fingerprinting enabled.
 *
 * Fast path: native `DecompressionStream` for the zlib data and a small unfilter in JS.
 * Fallback: the pure-Haxe `format` library (much slower).
 *
 * Pixels are returned as 0xAARRGGBB, matching `format.png.Tools.extract32`.
 */
class PNGLoader {
	public static function loadImages(sources:Array<String>, onFinished:(pixelData:Array<Array<Int>>) -> Void, onError:Void -> Void = null):Void {
		final native = Syntax.code("typeof DecompressionStream !== 'undefined'");
		Promise.all([
			for (source in sources)
				Browser.window.fetch(source).then(response -> {
					if (!response.ok)
						throw source + ": HTTP " + response.status;
					response.arrayBuffer();
				}).then(buf -> native ? decodeNative(buf) : Promise.resolve(decodeFormat(buf)))
		]).then(pngs -> {
			// Decoder only indexes and reads .length, so a typed array works as Array<Int>
			onFinished(cast pngs);
		}).catchError(error -> {
			Browser.console.error(error);
			if (onError != null)
				onError();
		});
	}

	static function decodeFormat(buf:ArrayBuffer):Uint32Array {
		final bytes = Tools.extract32(new Reader(new BytesInput(Bytes.ofData(buf))).read());
		return new Uint32Array(bytes.getData());
	}

	static function decodeNative(buf:ArrayBuffer):Promise<Uint32Array> {
		final view = new DataView(buf);
		final bytes = new Uint8Array(buf);
		var pos = 8; // signature
		var width = 0;
		var height = 0;
		var colorType = -1;
		final idat:Array<Uint8Array> = [];
		while (pos + 8 <= bytes.length) {
			final len = view.getUint32(pos);
			final type = String.fromCharCode(bytes[pos + 4]) + String.fromCharCode(bytes[pos + 5]) + String.fromCharCode(bytes[pos + 6])
				+ String.fromCharCode(bytes[pos + 7]);
			final data = pos + 8;
			switch type {
				case "IHDR":
					width = view.getUint32(data);
					height = view.getUint32(data + 4);
					final bitDepth = bytes[data + 8];
					colorType = bytes[data + 9];
					final interlace = bytes[data + 12];
					if (bitDepth != 8 || (colorType != 2 && colorType != 6) || interlace != 0)
						return Promise.resolve(decodeFormat(buf)); // unusual format: use the generic decoder
				case "IDAT":
					idat.push(bytes.subarray(data, data + len));
				case "IEND":
					break;
				case _:
			}
			pos = data + len + 4; // skip CRC
		}
		final stream:Dynamic = Syntax.code("new Blob({0}).stream().pipeThrough(new DecompressionStream('deflate'))", idat);
		return Syntax.code("new Response({0}).arrayBuffer()", stream).then((raw:ArrayBuffer) -> unfilter(new Uint8Array(raw), width, height,
			colorType == 6 ? 4 : 3));
	}

	static function unfilter(raw:Uint8Array, w:Int, h:Int, bpp:Int):Uint32Array {
		final stride = w * bpp;
		var prev = new Uint8Array(stride);
		var cur = new Uint8Array(stride);
		final out = new Uint32Array(w * h);
		var src = 0;
		var o = 0;
		for (y in 0...h) {
			final filter = raw[src++];
			for (i in 0...stride) {
				final x = raw[src++];
				final a = i >= bpp ? cur[i - bpp] : 0;
				final b = prev[i];
				cur[i] = switch filter {
					case 0: x;
					case 1: x + a;
					case 2: x + b;
					case 3: x + ((a + b) >> 1);
					case 4:
						final c = i >= bpp ? prev[i - bpp] : 0;
						final p = a + b - c;
						final pa = abs(p - a);
						final pb = abs(p - b);
						final pc = abs(p - c);
						x + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c);
					case _: throw "invalid PNG filter " + filter;
				}
			}
			var i = 0;
			for (_ in 0...w) {
				final r = cur[i];
				final g = cur[i + 1];
				final bl = cur[i + 2];
				final al = bpp == 4 ? cur[i + 3] : 0xff;
				out[o++] = al << 24 | r << 16 | g << 8 | bl;
				i += bpp;
			}
			final t = prev;
			prev = cur;
			cur = t;
		}
		return out;
	}
}
