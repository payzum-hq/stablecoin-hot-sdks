package stablecoin;

import haxe.Http;
import haxe.Json;
import haxe.exceptions.ArgumentException;

/**
	Haxe SDK for submitting listings to https://stablecoin.hot.
	Homepage: https://stablecoin.hot
	Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

	On sys targets the request is synchronous and `timeoutMs` is applied to the
	socket (verified on neko). The eval/interp runtime ignores socket timeouts,
	so there a dead connection blocks until the OS gives up. On js the callback
	fires asynchronously and the browser/runtime controls the timeout.
**/
class SubmitClient {
	public static inline var DEFAULT_BASE_URL:String = "https://stablecoin.hot";
	public static inline var DEFAULT_TIMEOUT_MS:Int = 15000;
	static inline var USER_AGENT:String = "stablecoin-hot-submit-haxe/0.1.0";

	public final token:String;
	public final baseUrl:String;
	public final timeoutMs:Int;

	/**
		Throws `haxe.exceptions.ArgumentException` for a blank token, a non-http(s)
		base URL or a non-positive timeout.
	**/
	public function new(token:String, ?baseUrl:String, ?timeoutMs:Int) {
		var trimmed = token == null ? "" : StringTools.trim(token);
		if (trimmed.length == 0) {
			throw new ArgumentException("token", "A stablecoin.hot API token is required.");
		}
		var base = stripTrailingSlashes(baseUrl == null ? DEFAULT_BASE_URL : StringTools.trim(baseUrl));
		if (!StringTools.startsWith(base, "https://") && !StringTools.startsWith(base, "http://")) {
			throw new ArgumentException("baseUrl", "baseUrl must start with http:// or https://.");
		}
		var timeout = timeoutMs == null ? DEFAULT_TIMEOUT_MS : timeoutMs;
		if (timeout <= 0) {
			throw new ArgumentException("timeoutMs", "timeoutMs must be positive.");
		}
		this.token = trimmed;
		this.baseUrl = base;
		this.timeoutMs = timeout;
	}

	static function stripTrailingSlashes(value:String):String {
		var result = value;
		while (StringTools.endsWith(result, "/")) {
			result = result.substr(0, result.length - 1);
		}
		return result;
	}

	static function failure(status:Int, code:String, body:String, ?issues:Array<Dynamic>):SubmitOutcome {
		return Failure({status: status, code: code, issues: issues == null ? [] : issues, body: body});
	}

	/**
		POST `payload` (an anonymous object) to `<baseUrl>/api/v1/submit` with a
		Bearer token. `onDone` is called exactly once.
	**/
	public function submit(payload:Dynamic, onDone:SubmitOutcome->Void):Void {
		if (payload == null || Type.typeof(payload) != TObject) {
			onDone(failure(0, "invalid_payload", "Submission payload must be an object."));
			return;
		}
		var body = Json.stringify(payload);
		var status = 0;
		var completed = false;
		var finish = function(outcome:SubmitOutcome) {
			if (completed)
				return;
			completed = true;
			onDone(outcome);
		};

		var http = new Http('${baseUrl}/api/v1/submit');
		#if sys
		http.cnxTimeout = timeoutMs / 1000;
		#end
		http.setHeader("Authorization", "Bearer " + token);
		http.setHeader("Content-Type", "application/json");
		http.setHeader("Accept", "application/json");
		http.setHeader("User-Agent", USER_AGENT);
		http.setPostData(body);
		http.onStatus = function(code:Int) {
			status = code;
		};
		http.onData = function(data:String) {
			finish(parseResponse(status, data));
		};
		http.onError = function(message:String) {
			// haxe.Http reports non-2xx responses through onError; keep their body.
			var bytes = http.responseBytes;
			var raw = bytes != null && bytes.length > 0 ? bytes.getString(0, bytes.length) : message;
			finish(status > 0 ? parseResponse(status, raw) : transportFailure(message));
		};
		try {
			http.request(true);
		} catch (e:haxe.Exception) {
			finish(failure(0, "network_error", "Could not reach stablecoin.hot: " + e.message));
		}
	}

	static function transportFailure(message:String):SubmitOutcome {
		// sys sockets report an expired timeout as haxe.io.Error.Blocked.
		var lower = message.toLowerCase();
		if (lower == "blocked" || lower.indexOf("timeout") >= 0 || lower.indexOf("timed out") >= 0) {
			return failure(0, "timeout", "Request timed out.");
		}
		return failure(0, "network_error", "Could not reach stablecoin.hot: " + message);
	}

	/** Map an HTTP status and raw body to an outcome. **/
	public static function parseResponse(status:Int, raw:String):SubmitOutcome {
		var decoded:Dynamic = null;
		try {
			decoded = Json.parse(raw);
		} catch (_:haxe.Exception) {
			decoded = null;
		}
		var isObject = decoded != null && Type.typeof(decoded) == TObject;
		if (status >= 200 && status < 300) {
			var redirect:Dynamic = isObject ? Reflect.field(decoded, "redirect") : null;
			if (Std.isOfType(redirect, String) && (redirect : String).length > 0) {
				var idField:Dynamic = Reflect.field(decoded, "submission_id");
				return Success({redirect: redirect, submissionId: Std.isOfType(idField, String) ? idField : ""});
			}
			return failure(status, "invalid_response", raw);
		}
		var code = "http_" + status;
		var issues:Array<Dynamic> = [];
		if (isObject) {
			var errField:Dynamic = Reflect.field(decoded, "error");
			if (Std.isOfType(errField, String) && (errField : String).length > 0) {
				code = errField;
			}
			var issuesField:Dynamic = Reflect.field(decoded, "issues");
			if (Std.isOfType(issuesField, Array)) {
				issues = issuesField;
			}
		}
		return failure(status, code, raw, issues);
	}
}
