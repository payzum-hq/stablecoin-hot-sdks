with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

package Stablecoin_Hot_Submit is

   --  Ada SDK for submitting listings to https://stablecoin.hot.
   --  Homepage: https://stablecoin.hot
   --  Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
   --
   --  HTTPS transport uses the system curl executable (certificate
   --  verification on, redirects off, honours the usual *_proxy variables).
   --  The token and payload are passed to curl through stdin, never through
   --  the command line or temporary files.

   Default_Base_URL    : constant String := "https://stablecoin.hot";
   Default_Timeout_Sec : constant Positive := 15;

   type Submit_Result is record
      Redirect      : Unbounded_String;
      Submission_Id : Unbounded_String;
   end record;

   --  Status is the HTTP status (0 for network/timeout failures), Code the
   --  API error code, Issues the raw JSON array of validation issues sent
   --  with invalid_payload (empty when absent), Response_Body the raw body
   --  or a human-readable message.
   type Submit_Error is record
      Status        : Natural := 0;
      Code          : Unbounded_String;
      Issues        : Unbounded_String;
      Response_Body : Unbounded_String;
   end record;

   type Submit_Outcome is record
      Success : Boolean := False;
      Result  : Submit_Result;
      Error   : Submit_Error;
   end record;

   type Client is private;

   Invalid_Argument : exception;

   --  Raises Invalid_Argument if Token is blank, contains control or quote
   --  characters, or if Base_URL is not http(s).
   function Create
     (Token       : String;
      Base_URL    : String := Default_Base_URL;
      Timeout_Sec : Positive := Default_Timeout_Sec) return Client;

   --  Payload must be a JSON object string. Returns a Submit_Outcome
   --  describing either the accepted submission or the API/network error.
   function Submit (C : Client; Payload : String) return Submit_Outcome;

   --  Maps an HTTP status and raw body to an outcome. Exposed for tests and
   --  for callers that use their own HTTP stack.
   function Parse_Response
     (Status : Natural; Raw : String) return Submit_Outcome;

private

   type Client is record
      Token       : Unbounded_String;
      Base_URL    : Unbounded_String;
      Timeout_Sec : Positive := Default_Timeout_Sec;
   end record;

end Stablecoin_Hot_Submit;
