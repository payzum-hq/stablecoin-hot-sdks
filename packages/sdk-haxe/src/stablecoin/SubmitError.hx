package stablecoin;

/**
	`status` is the HTTP status (0 for network/timeout/argument failures), `code`
	the API error code, `issues` the validation issues sent with `invalid_payload`
	and `body` the raw response body or a human-readable message.
**/
typedef SubmitError = {
	var status:Int;
	var code:String;
	var issues:Array<Dynamic>;
	var body:String;
}
