# stablecoin_hot_submit (Ada)

Ada SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) using
an API token created at https://stablecoin.hot/developers/.

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Alire: https://alire.ada.dev/crates/stablecoin_hot_submit.html

## Install

```bash
alr with stablecoin_hot_submit
```

HTTPS goes through the system `curl` executable (declared as an Alire external
dependency), with certificate verification on, redirects off and the usual
`https_proxy` variables honoured. The token and payload are passed to curl on
stdin, never on the command line or in temporary files.

## Usage

```ada
with Ada.Text_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Stablecoin_Hot_Submit; use Stablecoin_Hot_Submit;

procedure Demo is
   Payload : constant String :=
     "{""name"":""Acme"",""tagline"":""Pay bills with USDC."","
     & """website"":""https://acme.example"",""categories"":[""payments""],"
     & """contact_email"":""founder@acme.example"",""tier_requested"":""free""}";
   C       : constant Client := Create ("STABLECOIN_HOT_TOKEN");
   Outcome : constant Submit_Outcome := Submit (C, Payload);
begin
   if Outcome.Success then
      Ada.Text_IO.Put_Line (To_String (Outcome.Result.Redirect));
   else
      Ada.Text_IO.Put_Line
        ("failed:" & Natural'Image (Outcome.Error.Status) & " "
         & To_String (Outcome.Error.Code));
   end if;
end Demo;
```

`Create (Token, Base_URL => ..., Timeout_Sec => ...)` raises
`Invalid_Argument` for a blank token, a non-http(s) base URL or values with
quotes/control characters. `Submit` never raises: failures come back in
`Outcome.Error` (`Status` is `0` for network and timeout errors; `Issues` holds
the raw JSON array sent with `invalid_payload`).

## Development

```bash
alr build
alr exec -- gprbuild -P stablecoin_hot_submit_tests.gpr
./test_main   # offline mapping tests, refused/timeout checks, live TLS check (expects 401)
```
