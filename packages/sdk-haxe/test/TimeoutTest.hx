import stablecoin.SubmitClient;

/**
	Timeout mapping check. Run on a target that honours socket timeouts (neko):
	haxe -cp src -cp test -main TimeoutTest -neko /tmp/t.n && neko /tmp/t.n
	It opens a local listener that never answers and expects `0:timeout`.
**/
class TimeoutTest {
	static function main() {
		var server = new sys.net.Socket();
		server.bind(new sys.net.Host("127.0.0.1"), 0);
		server.listen(1);
		var port = server.host().port;
		var code = "none";
		new SubmitClient("t", 'http://127.0.0.1:$port', 300).submit({name: "Acme"}, function(outcome) {
			code = switch (outcome) {
				case Success(_): "ok";
				case Failure(e): e.status + ":" + e.code;
			}
		});
		server.close();
		Sys.println("timeout outcome: " + code);
		if (code != "0:timeout")
			Sys.exit(1);
		Sys.println("haxe timeout test passed");
	}
}
