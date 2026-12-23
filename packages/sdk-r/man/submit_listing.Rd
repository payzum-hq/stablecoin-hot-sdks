\name{submit_listing}
\alias{submit_listing}
\title{Submit a listing to the stablecoin.hot directory}
\description{
Sends one listing submission to the stablecoin.hot directory review queue.
}
\usage{
submit_listing(client, payload)
}
\arguments{
\item{client}{Client created with \code{\link{submit_client}}.}
\item{payload}{Named list matching the directory submission payload
(\code{name}, \code{tagline}, \code{website}, \code{categories},
\code{contact_email}, ...). Wrap array fields in \code{list()}.}
}
\value{
A list with \code{redirect} and \code{submission_id}.
}
\details{
Sends \code{POST /api/v1/submit} with \code{Authorization: Bearer <token>}.
The request is never retried. Failures signal a \code{stablecoin_hot_error}
condition with fields \code{status} (0 for network errors), \code{code}
(for example \code{rate_limited} or \code{invalid_payload}), \code{issues}
and \code{body}.
}
\examples{
\dontrun{
client <- submit_client(Sys.getenv("STABLECOIN_HOT_TOKEN"))
submit_listing(client, list(
  name = "Acme",
  tagline = "Pay bills with USDC.",
  website = "https://acme.example",
  categories = list("payments"),
  contact_email = "founder@acme.example"
))
}
}
