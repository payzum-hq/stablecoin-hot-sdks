import haxe.exceptions.ArgumentException;
import stablecoin.SubmitClient;
import stablecoin.SubmitOutcome;

class Main {
	static var failures = 0;

	static function check(label:String, ok:Bool) {
		if (!ok) {
			failures++;
			Sys.println("FAIL: " + label);
		}
	}

	static function codeOf(outcome:SubmitOutcome):String {
		return switch (outcome) {
			case Success(_): "ok";
			case Failure(error): error.status + ":" + error.code;
		}
	}

	static function rejects(make:() -> Void):Bool {
		try {
			make();
			return false;
		} catch (_:ArgumentException) {
			return true;
		}
	}

	static function submitSync(client:SubmitClient):SubmitOutcome {
		var result:Null<SubmitOutcome> = null;
		client.submit({
			name: "Acme",
			tagline: "Pay bills with USDC.",
			website: "https://acme.test",
			categories: ["payments"],
			contact_email: "a@acme.test"
		}, function(outcome) result = outcome);
		if (result == null)
			throw "request did not complete synchronously";
		return result;
	}

	static function main() {
		check("blank token", rejects(() -> new SubmitClient("   ")));
		check("bad base url", rejects(() -> new SubmitClient("t", "ftp://x")));
		check("bad timeout", rejects(() -> new SubmitClient("t", null, 0)));
		check("base url normalised", new SubmitClient(" t ", "https://x.test//").baseUrl == "https://x.test");

		switch (SubmitClient.parseResponse(200, '{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}')) {
			case Success(r): check("success parse", r.redirect == "/directory/submit/thanks/" && r.submissionId == "sub_1");
			case Failure(_): check("success parse", false);
		}
		check("429", codeOf(SubmitClient.parseResponse(429, '{"error":"rate_limited"}')) == "429:rate_limited");
		check("502 html", codeOf(SubmitClient.parseResponse(502, "<html>")) == "502:http_502");
		check("empty 200", codeOf(SubmitClient.parseResponse(200, "")) == "200:invalid_response");
		check("blank redirect", codeOf(SubmitClient.parseResponse(200, '{"redirect":""}')) == "200:invalid_response");
		switch (SubmitClient.parseResponse(400, '{"error":"invalid_payload","issues":[{"path":"name"}]}')) {
			case Failure(e): check("issues", e.code == "invalid_payload" && e.issues.length == 1);
			case Success(_): check("issues", false);
		}

		var invalidPayload:SubmitOutcome = null;
		new SubmitClient("t").submit(null, function(o) invalidPayload = o);
		check("null payload", codeOf(invalidPayload) == "0:invalid_payload");

		check("connection refused", codeOf(submitSync(new SubmitClient("t", "http://127.0.0.1:1", 2000))) == "0:network_error");

		var live = codeOf(submitSync(new SubmitClient("sh_dir_invalid")));
		Sys.println("live: " + live);
		check("live 401", live == "401:invalid_token");

		if (failures > 0)
			Sys.exit(1);
		Sys.println("haxe sdk tests passed");
	}
}
