package stablecoin;

enum SubmitOutcome {
	Success(result:SubmitResult);
	Failure(error:SubmitError);
}
