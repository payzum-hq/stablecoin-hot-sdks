\name{submit_client}
\alias{submit_client}
\title{Create a stablecoin.hot submit client}
\description{
Builds a client holding the API token and connection settings used by
\code{\link{submit_listing}}.
}
\usage{
submit_client(token, base_url = "https://stablecoin.hot", timeout = 15, transport = NULL)
}
\arguments{
\item{token}{API token created at \url{https://stablecoin.hot/developers/}.}
\item{base_url}{API host, defaults to \url{https://stablecoin.hot}.}
\item{timeout}{Request timeout in seconds (positive, finite).}
\item{transport}{Optional function used in tests. It receives \code{url},
\code{headers}, \code{body} and \code{timeout} and returns
\code{list(status_code, content)}.}
}
\value{
A \code{stablecoin_hot_client} object to pass to \code{\link{submit_listing}}.
Invalid arguments signal a \code{stablecoin_hot_error} condition.
}
\examples{
client <- submit_client("sh_dir_example_token")
}
