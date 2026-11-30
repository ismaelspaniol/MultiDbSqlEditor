unit Domain.SqlScriptUtils;

{$mode objfpc}{$H+}

interface

uses
  Classes,
  SysUtils,
  Domain.DatabaseTypes;

type
  TFirebirdPsqlPhase = (
    fppNone,
    fppHeader,
    fppDeclare,
    fppBody
  );

  TFirebirdPsqlTracker = record
    Phase: TFirebirdPsqlPhase;
    ParenDepth: Integer;
    BlockDepth: Integer;
    HeaderWordCount: Integer;
    HeaderWords: array[0..3] of string;
    JustSawAs: Boolean;
    PrevWord: string;
    InSubRoutine: Boolean;
    SubRoutineHasBody: Boolean;
  end;

procedure FirebirdPsqlTrackerReset(var ATracker: TFirebirdPsqlTracker);
function FirebirdPsqlTrackerSuppressesSemicolon(const ATracker: TFirebirdPsqlTracker): Boolean;
procedure FirebirdPsqlTrackerFeedParen(var ATracker: TFirebirdPsqlTracker; const ACh: Char);
function FirebirdPsqlTrackerFeedWord(var ATracker: TFirebirdPsqlTracker; const AWordUpper: string): Boolean;

function EscapeSqlLit(const AValue: string): string;
function NormalizeCodeText(const AStr: string; const AIgnoreWhitespace: Boolean): string;
function StartsWithAsKw(const ASource: string): Boolean;
function ExtractCommaIdentList(const ACommaText: string): TStringList;
procedure SplitSqlScriptStatements(
  const AScript: string;
  const ADbType: TDatabaseType;
  const ATarget: TStrings
);

implementation

procedure FirebirdPsqlTrackerReset(var ATracker: TFirebirdPsqlTracker);
begin
  ATracker.Phase := fppNone;
  ATracker.ParenDepth := 0;
  ATracker.BlockDepth := 0;
  ATracker.HeaderWordCount := 0;
  ATracker.HeaderWords[0] := '';
  ATracker.HeaderWords[1] := '';
  ATracker.HeaderWords[2] := '';
  ATracker.HeaderWords[3] := '';
  ATracker.JustSawAs := False;
  ATracker.PrevWord := '';
  ATracker.InSubRoutine := False;
  ATracker.SubRoutineHasBody := False;
end;

function FirebirdPsqlTrackerSuppressesSemicolon(const ATracker: TFirebirdPsqlTracker): Boolean;
begin
  Result := ATracker.Phase in [fppDeclare, fppBody];
end;

procedure FirebirdPsqlTrackerFeedParen(var ATracker: TFirebirdPsqlTracker; const ACh: Char);
begin
  if ACh = '(' then
    Inc(ATracker.ParenDepth)
  else if (ACh = ')') and (ATracker.ParenDepth > 0) then
    Dec(ATracker.ParenDepth);
  ATracker.PrevWord := '';
end;

function FirebirdPsqlTrackerFeedWord(var ATracker: TFirebirdPsqlTracker; const AWordUpper: string): Boolean;
  function IsPsqlObjectType(const AW: string): Boolean;
  begin
    Result := (AW = 'PROCEDURE') or (AW = 'TRIGGER') or (AW = 'FUNCTION') or (AW = 'PACKAGE');
  end;
begin
  Result := False;

  case ATracker.Phase of
    fppNone:
      begin
        if ATracker.ParenDepth = 0 then
        begin
          if ATracker.HeaderWordCount < 4 then
          begin
            ATracker.HeaderWords[ATracker.HeaderWordCount] := AWordUpper;
            Inc(ATracker.HeaderWordCount);
          end;
          if ((ATracker.HeaderWordCount = 2) and
              (ATracker.HeaderWords[0] = 'EXECUTE') and
              (ATracker.HeaderWords[1] = 'BLOCK')) or
             ((ATracker.HeaderWordCount = 2) and
              ((ATracker.HeaderWords[0] = 'CREATE') or
               (ATracker.HeaderWords[0] = 'RECREATE') or
               (ATracker.HeaderWords[0] = 'ALTER')) and
              IsPsqlObjectType(ATracker.HeaderWords[1])) or
             ((ATracker.HeaderWordCount = 4) and
              (ATracker.HeaderWords[0] = 'CREATE') and
              (ATracker.HeaderWords[1] = 'OR') and
              (ATracker.HeaderWords[2] = 'ALTER') and
              IsPsqlObjectType(ATracker.HeaderWords[3])) then
            ATracker.Phase := fppHeader;
        end;
      end;

    fppHeader:
      begin
        if ATracker.ParenDepth = 0 then
        begin
          if AWordUpper = 'AS' then
          begin
            ATracker.Phase := fppDeclare;
            ATracker.JustSawAs := True;
            ATracker.PrevWord := '';
            ATracker.InSubRoutine := False;
            ATracker.SubRoutineHasBody := False;
            ATracker.BlockDepth := 0;
          end
          else if AWordUpper = 'BEGIN' then
          begin
            ATracker.Phase := fppBody;
            ATracker.BlockDepth := 1;
          end;
        end;
      end;

    fppDeclare:
      begin
        if ATracker.JustSawAs then
        begin
          ATracker.JustSawAs := False;
          if AWordUpper = 'EXTERNAL' then
          begin
            ATracker.Phase := fppNone;
            Exit(False);
          end;
        end;

        if not ATracker.InSubRoutine then
        begin
          if (ATracker.PrevWord = 'DECLARE') and
             ((AWordUpper = 'FUNCTION') or (AWordUpper = 'PROCEDURE')) then
          begin
            ATracker.InSubRoutine := True;
            ATracker.SubRoutineHasBody := False;
            ATracker.BlockDepth := 0;
          end
          else if AWordUpper = 'BEGIN' then
          begin
            ATracker.Phase := fppBody;
            ATracker.BlockDepth := 1;
          end;
        end
        else
        begin
          if AWordUpper = 'BEGIN' then
          begin
            Inc(ATracker.BlockDepth);
            ATracker.SubRoutineHasBody := True;
          end
          else if AWordUpper = 'CASE' then
            Inc(ATracker.BlockDepth)
          else if AWordUpper = 'END' then
          begin
            if ATracker.BlockDepth > 0 then
              Dec(ATracker.BlockDepth);
            if ATracker.SubRoutineHasBody and (ATracker.BlockDepth = 0) then
            begin
              ATracker.InSubRoutine := False;
              ATracker.SubRoutineHasBody := False;
            end;
          end;
        end;

        ATracker.PrevWord := AWordUpper;
      end;

    fppBody:
      begin
        if (AWordUpper = 'BEGIN') or (AWordUpper = 'CASE') then
          Inc(ATracker.BlockDepth)
        else if AWordUpper = 'END' then
        begin
          if ATracker.BlockDepth > 0 then
            Dec(ATracker.BlockDepth);
          if ATracker.BlockDepth = 0 then
          begin
            FirebirdPsqlTrackerReset(ATracker);
            Exit(True);
          end;
        end;
      end;
  end;
end;

function EscapeSqlLit(const AValue: string): string;
begin
  Result := StringReplace(Trim(AValue), '''', '''''', [rfReplaceAll]);
end;

function NormalizeCodeText(const AStr: string; const AIgnoreWhitespace: Boolean): string;
var
  S: string;
  I: Integer;
  InSpace: Boolean;
begin
  S := StringReplace(AStr, #13#10, #10, [rfReplaceAll]);
  S := StringReplace(S, #13, #10, [rfReplaceAll]);
  S := Trim(S);
  while (S <> '') and (S[Length(S)] = ';') do
    S := TrimRight(Copy(S, 1, Length(S) - 1));
  if not AIgnoreWhitespace then
    Exit(S);

  Result := '';
  InSpace := False;
  for I := 1 to Length(S) do
  begin
    if S[I] in [' ', #9, #10, #13] then
    begin
      if not InSpace then
      begin
        Result := Result + ' ';
        InSpace := True;
      end;
    end
    else
    begin
      Result := Result + S[I];
      InSpace := False;
    end;
  end;
  Result := Trim(Result);
end;

function StartsWithAsKw(const ASource: string): Boolean;
var
  Upper: string;
begin
  Upper := UpperCase(TrimLeft(ASource));
  if Copy(Upper, 1, 2) <> 'AS' then
    Exit(False);
  if Length(Upper) = 2 then
    Exit(True);
  Result := Upper[3] in [#0..' '];
end;

function ExtractCommaIdentList(const ACommaText: string): TStringList;
var
  I: Integer;
begin
  Result := TStringList.Create;
  Result.StrictDelimiter := True;
  Result.Delimiter := ',';
  Result.DelimitedText := ACommaText;
  for I := Result.Count - 1 downto 0 do
  begin
    Result[I] := Trim(Result[I]);
    if Result[I] = '' then
      Result.Delete(I);
  end;
end;

procedure SplitSqlScriptStatements(
  const AScript: string;
  const ADbType: TDatabaseType;
  const ATarget: TStrings
);
var
  I, Len, StartPos, J, MatchedTermLen: Integer;
  Term, CurStmt, DollarTag, WordUpper: string;
  InSingleQuote, InDoubleQuote, InLineComment, InBlockComment, HasToken, IsQualifiedOrParam: Boolean;
  PsqlTracker: TFirebirdPsqlTracker;

  function StartsWithAt(const APos: Integer; const APat: string): Boolean;
  begin
    if (APat = '') or (APos < 1) or (APos + Length(APat) - 1 > Len) then
      Exit(False);
    Result := Copy(AScript, APos, Length(APat)) = APat;
  end;

  function StripLeadingCommentsAndWS(const S: string): string;
  var
    P, L: Integer;
  begin
    P := 1;
    L := Length(S);
    while P <= L do
    begin
      while (P <= L) and (S[P] in [' ', #9, #10, #13]) do
        Inc(P);
      if (P < L) and (S[P] = '-') and (S[P + 1] = '-') then
      begin
        Inc(P, 2);
        while (P <= L) and (S[P] <> #10) do
          Inc(P);
        Continue;
      end;
      if (P < L) and (S[P] = '/') and (S[P + 1] = '*') then
      begin
        Inc(P, 2);
        while (P < L) and not ((S[P] = '*') and (S[P + 1] = '/')) do
          Inc(P);
        if P < L then
          Inc(P, 2)
        else
          P := L + 1;
        Continue;
      end;
      Break;
    end;
    Result := Trim(Copy(S, P, MaxInt));
  end;

  function TryHandleFirebirdSetTerm(const AStmt: string): Boolean;
  var
    CleanStmt, Tok0, Tok1, Tok2: string;
    P, L: Integer;

    function NextWord: string;
    var
      StartIdx: Integer;
    begin
      while (P <= L) and (CleanStmt[P] in [' ', #9, #10, #13]) do
        Inc(P);
      StartIdx := P;
      while (P <= L) and not (CleanStmt[P] in [' ', #9, #10, #13]) do
        Inc(P);
      Result := Copy(CleanStmt, StartIdx, P - StartIdx);
    end;

  begin
    Result := False;
    if ADbType <> dtFirebird then
      Exit;
    CleanStmt := StripLeadingCommentsAndWS(AStmt);
    L := Length(CleanStmt);
    if L < 8 then
      Exit;
    P := 1;
    Tok0 := NextWord;
    if not SameText(Tok0, 'SET') then
      Exit;
    Tok1 := NextWord;
    if not SameText(Tok1, 'TERM') then
      Exit;
    Tok2 := NextWord;
    if Tok2 <> '' then
      Term := Tok2;
    Result := True;
  end;

  procedure FlushStmt(const AEndIdx, AOldTermLen: Integer);
  var
    RawStmt: string;
  begin
    if AEndIdx >= StartPos then
      RawStmt := StripLeadingCommentsAndWS(Copy(AScript, StartPos, AEndIdx - StartPos + 1))
    else
      RawStmt := '';
    StartPos := AEndIdx + 1 + AOldTermLen;
    HasToken := False;
    FirebirdPsqlTrackerReset(PsqlTracker);
    if RawStmt = '' then
      Exit;

    if TryHandleFirebirdSetTerm(RawStmt) then
      Exit;

    ATarget.Add(RawStmt);
  end;

begin
  if ATarget = nil then
    Exit;
  ATarget.Clear;

  Len := Length(AScript);
  if Len = 0 then
    Exit;

  Term := ';';
  StartPos := 1;
  I := 1;
  InSingleQuote := False;
  InDoubleQuote := False;
  InLineComment := False;
  InBlockComment := False;
  DollarTag := '';
  HasToken := False;
  FirebirdPsqlTrackerReset(PsqlTracker);

  while I <= Len do
  begin
    if InLineComment then
    begin
      if AScript[I] = #10 then
        InLineComment := False;
      Inc(I);
      Continue;
    end;

    if InBlockComment then
    begin
      if (I < Len) and (AScript[I] = '*') and (AScript[I + 1] = '/') then
      begin
        InBlockComment := False;
        Inc(I, 2);
      end
      else
        Inc(I);
      Continue;
    end;

    if DollarTag <> '' then
    begin
      if StartsWithAt(I, DollarTag) then
      begin
        Inc(I, Length(DollarTag));
        DollarTag := '';
      end
      else
        Inc(I);
      Continue;
    end;

    if InSingleQuote then
    begin
      if AScript[I] = '''' then
      begin
        if (I < Len) and (AScript[I + 1] = '''') then
          Inc(I, 2)
        else
        begin
          InSingleQuote := False;
          Inc(I);
        end;
      end
      else
        Inc(I);
      Continue;
    end;

    if InDoubleQuote then
    begin
      if AScript[I] = '"' then
      begin
        if (I < Len) and (AScript[I + 1] = '"') then
          Inc(I, 2)
        else
        begin
          InDoubleQuote := False;
          Inc(I);
        end;
      end
      else
        Inc(I);
      Continue;
    end;

    { Comentários }
    if (I < Len) and (AScript[I] = '-') and (AScript[I + 1] = '-') then
    begin
      InLineComment := True;
      Inc(I, 2);
      Continue;
    end;
    if (I < Len) and (AScript[I] = '/') and (AScript[I + 1] = '*') then
    begin
      InBlockComment := True;
      Inc(I, 2);
      Continue;
    end;

    { Strings e identificadores }
    if AScript[I] = '''' then
    begin
      HasToken := True;
      InSingleQuote := True;
      Inc(I);
      Continue;
    end;
    if AScript[I] = '"' then
    begin
      HasToken := True;
      InDoubleQuote := True;
      Inc(I);
      Continue;
    end;

    { Dollar-quoting do PostgreSQL: $$...$$ ou $tag$...$tag$ }
    if (ADbType = dtPostgreSQL) and (AScript[I] = '$') then
    begin
      J := I + 1;
      while (J <= Len) and (AScript[J] in ['A'..'Z', 'a'..'z', '0'..'9', '_']) do
        Inc(J);
      if (J <= Len) and (AScript[J] = '$') then
      begin
        DollarTag := Copy(AScript, I, J - I + 1);
        HasToken := True;
        I := J + 1;
        Continue;
      end;
    end;

    { Checa diretiva "SET TERM <new> ;" ou terminador atual }
    if StartsWithAt(I, Term) then
    begin
      if (ADbType = dtFirebird) and (Term = ';') and FirebirdPsqlTrackerSuppressesSemicolon(PsqlTracker) then
      begin
        HasToken := True;
        Inc(I);
        Continue;
      end;
      MatchedTermLen := Length(Term);
      if HasToken then
        FlushStmt(I - 1, MatchedTermLen)
      else
        StartPos := I + MatchedTermLen;
      Inc(I, MatchedTermLen);
      Continue;
    end;

    if (ADbType = dtFirebird) and (Term = ';') then
    begin
      if AScript[I] in ['(', ')'] then
      begin
        HasToken := True;
        FirebirdPsqlTrackerFeedParen(PsqlTracker, AScript[I]);
        Inc(I);
        Continue;
      end;
      if AScript[I] in ['A'..'Z', 'a'..'z', '_'] then
      begin
        IsQualifiedOrParam := (I > 1) and (AScript[I - 1] in ['.', ':']);
        J := I;
        while (J <= Len) and (AScript[J] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) do
          Inc(J);
        HasToken := True;
        WordUpper := UpperCase(Copy(AScript, I, J - I));
        I := J;
        if (not IsQualifiedOrParam) and FirebirdPsqlTrackerFeedWord(PsqlTracker, WordUpper) then
          FlushStmt(J - 1, 0);
        Continue;
      end;
    end;

    if not (AScript[I] in [' ', #9, #10, #13]) then
      HasToken := True;
    Inc(I);
  end;

  if StartPos <= Len then
  begin
    CurStmt := Trim(Copy(AScript, StartPos, Len - StartPos + 1));
    if (CurStmt <> '') and HasToken then
    begin
      if not TryHandleFirebirdSetTerm(CurStmt) then
        ATarget.Add(CurStmt);
    end;
  end;
end;

end.
