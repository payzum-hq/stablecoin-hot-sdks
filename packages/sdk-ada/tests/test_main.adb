with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Stablecoin_Hot_Submit; use Stablecoin_Hot_Submit;

procedure Test_Main is
   Payload : constant String :=
     "{""name"":""Acme \""Pay\"""",""tagline"":""Pay bills with USDC."","
     & """website"":""https://acme.test"",""categories"":[""payments""],"
     & """contact_email"":""a@acme.test""}";

   Failures : Natural := 0;

   procedure Check (Label : String; OK : Boolean) is
   begin
      if not OK then
         Put_Line ("FAIL: " & Label);
         Failures := Failures + 1;
      end if;
   end Check;

   function Code_Of (O : Submit_Outcome) return String is
     (if O.Success then "ok"
      else Natural'Image (O.Error.Status) & " " & To_String (O.Error.Code));

   function Rejects (Token, Base : String) return Boolean is
   begin
      declare
         Unused : constant Client := Create (Token, Base);
      begin
         return False;
      end;
   exception
      when Invalid_Argument =>
         return True;
   end Rejects;
begin
   Check ("blank token", Rejects ("   ", Default_Base_URL));
   Check ("bad base", Rejects ("t", "ftp://x"));
   Check ("quote in token", Rejects ("a""b", Default_Base_URL));
   Check ("newline in token",
          Rejects ("a" & ASCII.LF & "b", Default_Base_URL));

   declare
      O : constant Submit_Outcome := Parse_Response
        (200, "{""redirect"":""/directory/submit/thanks/"","
              & """submission_id"":""sub_1""}");
   begin
      Check ("success", O.Success
             and then To_String (O.Result.Redirect)
                        = "/directory/submit/thanks/"
             and then To_String (O.Result.Submission_Id) = "sub_1");
   end;
   Check ("429", Code_Of (Parse_Response (429, "{""error"":""rate_limited""}"))
          = " 429 rate_limited");
   Check ("502", Code_Of (Parse_Response (502, "<html>")) = " 502 http_502");
   Check ("empty 200",
          Code_Of (Parse_Response (200, "")) = " 200 invalid_response");
   Check ("blank redirect",
          Code_Of (Parse_Response (200, "{""redirect"":""""}"))
          = " 200 invalid_response");
   declare
      O : constant Submit_Outcome := Parse_Response
        (400, "{""error"":""invalid_payload"","
              & """issues"":[{""path"":""a]""}]}");
   begin
      Check ("issues", To_String (O.Error.Issues) = "[{""path"":""a]""}]");
   end;

   Check ("connection refused",
          Code_Of (Submit (Create ("t", "http://127.0.0.1:1"), Payload))
          = " 0 network_error");
   Check ("timeout",
          Code_Of (Submit (Create ("t", "http://10.255.255.1", 1), Payload))
          = " 0 timeout");

   declare
      Live : constant String :=
        Code_Of (Submit (Create ("sh_dir_invalid"), Payload));
   begin
      Put_Line ("live:" & Live);
      Check ("live 401", Live = " 401 invalid_token");
   end;

   if Failures = 0 then
      Put_Line ("ada sdk tests passed");
   else
      Set_Exit_Status (Failure);
   end if;
end Test_Main;
