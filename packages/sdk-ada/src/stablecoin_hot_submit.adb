with Ada.Strings;
with Ada.Strings.Fixed;
with GNAT.Expect;
with GNAT.OS_Lib;
use type GNAT.OS_Lib.String_Access;

package body Stablecoin_Hot_Submit is

   User_Agent : constant String := "stablecoin-hot-submit-ada/0.1.0";

   --  curl exit codes: 28 = operation timed out.
   Curl_Timeout : constant := 28;

   Status_Marker : constant String := ASCII.LF & "__STABLECOIN_HOT_STATUS__:";

   function Trimmed (S : String) return String is
     (Ada.Strings.Fixed.Trim (S, Ada.Strings.Both));

   function Strip_Trailing_Slashes (S : String) return String is
      Last : Natural := S'Last;
   begin
      while Last >= S'First and then S (Last) = '/' loop
         Last := Last - 1;
      end loop;
      return S (S'First .. Last);
   end Strip_Trailing_Slashes;

   function Starts_With (S, Prefix : String) return Boolean is
     (S'Length >= Prefix'Length
      and then S (S'First .. S'First + Prefix'Length - 1) = Prefix);

   --  Values are embedded in a curl config file read from stdin, so quotes,
   --  backslashes and control characters must never reach it.
   function Is_Safe_Config_Value (S : String) return Boolean is
   begin
      for Ch of S loop
         if Ch < ' ' or else Ch = '"' or else Ch = '\'
           or else Character'Pos (Ch) = 127
         then
            return False;
         end if;
      end loop;
      return True;
   end Is_Safe_Config_Value;

   function Failure
     (Status : Natural; Code, Response_Body : String;
      Issues : String := "") return Submit_Outcome
   is
     (Success => False,
      Result  => (others => Null_Unbounded_String),
      Error   => (Status        => Status,
                  Code          => To_Unbounded_String (Code),
                  Issues        => To_Unbounded_String (Issues),
                  Response_Body => To_Unbounded_String (Response_Body)));

   function Create
     (Token       : String;
      Base_URL    : String := Default_Base_URL;
      Timeout_Sec : Positive := Default_Timeout_Sec) return Client
   is
      Normalized_Token : constant String := Trimmed (Token);
      Normalized_Base  : constant String :=
        Strip_Trailing_Slashes (Trimmed (Base_URL));
   begin
      if Normalized_Token'Length = 0 then
         raise Invalid_Argument with "A stablecoin.hot API token is required.";
      end if;
      if not (Starts_With (Normalized_Base, "https://")
              or else Starts_With (Normalized_Base, "http://"))
      then
         raise Invalid_Argument
           with "Base URL must start with http:// or https://.";
      end if;
      if not Is_Safe_Config_Value (Normalized_Token)
        or else not Is_Safe_Config_Value (Normalized_Base)
      then
         raise Invalid_Argument
           with "Token and base URL must not contain quotes, backslashes "
                & "or control characters.";
      end if;
      return (Token       => To_Unbounded_String (Normalized_Token),
              Base_URL    => To_Unbounded_String (Normalized_Base),
              Timeout_Sec => Timeout_Sec);
   end Create;

   --  Index of the first character after `"Key"` and optional `:`/blanks,
   --  or 0 when the key is absent.
   function Value_Start (Raw, Key : String) return Natural is
      Pattern : constant String := """" & Key & """";
      Start   : constant Natural := Ada.Strings.Fixed.Index (Raw, Pattern);
      I       : Natural;
   begin
      if Start = 0 then
         return 0;
      end if;
      I := Start + Pattern'Length;
      while I <= Raw'Last
        and then (Raw (I) = ' ' or else Raw (I) = ':'
                  or else Raw (I) = ASCII.HT or else Raw (I) = ASCII.LF
                  or else Raw (I) = ASCII.CR)
      loop
         I := I + 1;
      end loop;
      return (if I > Raw'Last then 0 else I);
   end Value_Start;

   --  Minimal extractor for flat string fields of the API's JSON responses.
   function Find_String_Field (Raw, Key : String) return String is
      I     : Natural := Value_Start (Raw, Key);
      Value : Unbounded_String;
   begin
      if I = 0 or else Raw (I) /= '"' then
         return "";
      end if;
      I := I + 1;
      while I <= Raw'Last loop
         if Raw (I) = '\' and then I < Raw'Last then
            I := I + 1;
            case Raw (I) is
               when 'n' => Append (Value, ASCII.LF);
               when 't' => Append (Value, ASCII.HT);
               when 'r' => Append (Value, ASCII.CR);
               when others => Append (Value, Raw (I));
            end case;
         elsif Raw (I) = '"' then
            return To_String (Value);
         else
            Append (Value, Raw (I));
         end if;
         I := I + 1;
      end loop;
      return "";
   end Find_String_Field;

   --  Returns the raw JSON array text of Key (brackets included), or "".
   function Find_Array_Field (Raw, Key : String) return String is
      Start     : constant Natural := Value_Start (Raw, Key);
      Depth     : Natural := 0;
      In_String : Boolean := False;
      I         : Natural := Start;
   begin
      if Start = 0 or else Raw (Start) /= '[' then
         return "";
      end if;
      while I <= Raw'Last loop
         if In_String then
            if Raw (I) = '\' then
               I := I + 1;
            elsif Raw (I) = '"' then
               In_String := False;
            end if;
         elsif Raw (I) = '"' then
            In_String := True;
         elsif Raw (I) = '[' then
            Depth := Depth + 1;
         elsif Raw (I) = ']' then
            Depth := Depth - 1;
            if Depth = 0 then
               return Raw (Start .. I);
            end if;
         end if;
         I := I + 1;
      end loop;
      return "";
   end Find_Array_Field;

   function Parse_Response
     (Status : Natural; Raw : String) return Submit_Outcome
   is
   begin
      if Status in 200 .. 299 then
         declare
            Redirect : constant String := Find_String_Field (Raw, "redirect");
         begin
            if Redirect'Length = 0 then
               return Failure (Status, "invalid_response", Raw);
            end if;
            return (Success => True,
                    Result  =>
                      (Redirect      => To_Unbounded_String (Redirect),
                       Submission_Id => To_Unbounded_String
                         (Find_String_Field (Raw, "submission_id"))),
                    Error   => (others => <>));
         end;
      end if;
      declare
         Code : constant String := Find_String_Field (Raw, "error");
         Fallback : constant String :=
           "http_" & Trimmed (Natural'Image (Status));
      begin
         return Failure
           (Status, (if Code'Length > 0 then Code else Fallback), Raw,
            Issues => Find_Array_Field (Raw, "issues"));
      end;
   end Parse_Response;

   --  The whole curl config, payload included, is sent on stdin (-K -), so
   --  "@-" cannot be used for the body; instead the payload is embedded as
   --  a quoted config value using curl's config escaping rules.
   function Escape_Config (S : String) return String is
      Out_Buf : Unbounded_String;
   begin
      for Ch of S loop
         case Ch is
            when '"'     => Append (Out_Buf, "\""");
            when '\'     => Append (Out_Buf, "\\");
            when ASCII.LF => Append (Out_Buf, "\n");
            when ASCII.CR => Append (Out_Buf, "\r");
            when ASCII.HT => Append (Out_Buf, "\t");
            when others  => Append (Out_Buf, Ch);
         end case;
      end loop;
      return To_String (Out_Buf);
   end Escape_Config;

   function Curl_Config (C : Client; Payload : String) return String is
     ("url = """ & To_String (C.Base_URL) & "/api/v1/submit""" & ASCII.LF
      & "request = ""POST""" & ASCII.LF
      & "header = ""Authorization: Bearer " & To_String (C.Token) & """"
      & ASCII.LF
      & "header = ""Content-Type: application/json""" & ASCII.LF
      & "header = ""Accept: application/json""" & ASCII.LF
      & "user-agent = """ & User_Agent & """" & ASCII.LF
      & "data-binary = """ & Escape_Config (Payload) & """" & ASCII.LF
      & "max-time = " & Trimmed (Positive'Image (C.Timeout_Sec)) & ASCII.LF
      & "silent" & ASCII.LF
      & "show-error" & ASCII.LF
      & "write-out = """ & "\n__STABLECOIN_HOT_STATUS__:%{http_code}"""
      & ASCII.LF);

   --  Maps curl's exit code and output (body + status marker) to an outcome.
   function Interpret_Curl
     (Exit_Code : Integer; Output : String) return Submit_Outcome
   is
      Marker : constant Natural := Ada.Strings.Fixed.Index
        (Output, Status_Marker, Going => Ada.Strings.Backward);
      Status : Natural;
   begin
      if Exit_Code = Curl_Timeout then
         return Failure (0, "timeout", "Request timed out.");
      elsif Exit_Code /= 0 or else Marker = 0 then
         return Failure
           (0, "network_error", "Could not reach stablecoin.hot: " & Output);
      end if;
      Status := Natural'Value
        (Trimmed (Output (Marker + Status_Marker'Length .. Output'Last)));
      if Status = 0 then
         return Failure
           (0, "network_error", Output (Output'First .. Marker - 1));
      end if;
      return Parse_Response (Status, Output (Output'First .. Marker - 1));
   exception
      when Constraint_Error =>
         return Failure (0, "invalid_response", Output);
   end Interpret_Curl;

   function Submit (C : Client; Payload : String) return Submit_Outcome is
      Curl : GNAT.OS_Lib.String_Access :=
        GNAT.OS_Lib.Locate_Exec_On_Path ("curl");
      Args : GNAT.OS_Lib.Argument_List :=
        (1 => new String'("-K"), 2 => new String'("-"));
      Exit_Code : aliased Integer := 0;
      Outcome   : Submit_Outcome;
   begin
      if Curl = null then
         Outcome := Failure
           (0, "network_error", "curl executable not found on PATH.");
      else
         --  Output is captured first so Exit_Code is read only after curl
         --  has finished (actual parameter evaluation order is unspecified).
         --  The outer block catches exceptions raised while elaborating
         --  Output, which the inner block's handlers would not see.
         begin
            declare
               Output : constant String := GNAT.Expect.Get_Command_Output
                 (Command    => Curl.all,
                  Arguments  => Args,
                  Input      => Curl_Config (C, Payload),
                  Status     => Exit_Code'Access,
                  Err_To_Out => True);
            begin
               Outcome := Interpret_Curl (Exit_Code, Output);
            end;
         exception
            when GNAT.Expect.Process_Died | GNAT.Expect.Invalid_Process =>
               Outcome := Failure
                 (0, "network_error", "curl could not be started.");
         end;
      end if;
      GNAT.OS_Lib.Free (Curl);
      GNAT.OS_Lib.Free (Args (1));
      GNAT.OS_Lib.Free (Args (2));
      return Outcome;
   end Submit;

end Stablecoin_Hot_Submit;
