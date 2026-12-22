unit Presentation.SqlCompletionController;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Types, Math, Graphics, Controls, Menus, LCLIntf, LCLType,
  SynEdit, SynCompletion,
  Domain.DatabaseTypes,
  Domain.ConnectionProfile,
  Domain.QueryResult,
  Domain.SqlAliasResolver,
  Domain.AppLogger;

type
  TGetCompletionProfileEvent = function: TConnectionProfile of object;
  TExecuteMetadataQueryEvent = function(const ASQL: string): TQueryResult of object;

  { Controlador reutilizável de autocompletar SQL (Ctrl+Espaço) para Editores SQL, Views, Procedures e Triggers }
  TSqlCompletionController = class(TComponent)
  private
    FEditor: TSynEdit;
    FOnGetProfile: TGetCompletionProfileEvent;
    FOnExecuteMetadataQuery: TExecuteMetadataQueryEvent;
    FCompletion: TSynCompletion;
    FCachedTables: TStringList;
    FCachedColumns: TStringList;
    FAllCompletionCandidates: TStringList;
    FFilteredCandidateTypes: TStringList;
    FIsPopulatingCompletion: Boolean;
    FIncludeProceduralKeywords: Boolean;
    FDefaultTriggerTable: string;
    function CurrentProfile: TConnectionProfile;
    procedure EnsureTablesCached;
    function GetCaretByteOffsetInSQL: Integer;
    function ExtractPrefixBeforeCaret: string;
    function ExtractWordBeforeDot: string;
    function ExtractTriggerTargetTable(const ASQL: string): string;
    procedure LoadColumnsForTable(const ATableName: string; const ATarget: TStrings);
    procedure FilterCompletionList(const AFilter: string);
    procedure AdjustCompletionWidth;
    procedure CompletionSearchPosition(var APosition: Integer);
    function CompletionPaintItem(
      const AKey: string;
      ACanvas: TCanvas;
      X, Y: Integer;
      Selected: Boolean;
      Index: Integer
    ): Boolean;
    function CompletionMeasureItem(
      const AKey: string;
      ACanvas: TCanvas;
      Selected: Boolean;
      Index: Integer
    ): TPoint;
    procedure CompletionExecute(Sender: TObject);
    procedure CompletionKeyNextChar(Sender: TObject);
    procedure CompletionKeyPrevChar(Sender: TObject);
  public
    constructor Create(
      AOwner: TComponent;
      const AEditor: TSynEdit;
      const AOnGetProfile: TGetCompletionProfileEvent;
      const AOnExecuteMetadataQuery: TExecuteMetadataQueryEvent
    ); reintroduce;
    destructor Destroy; override;
    procedure ClearMetadataCache;
    property IncludeProceduralKeywords: Boolean
      read FIncludeProceduralKeywords write FIncludeProceduralKeywords;
    property DefaultTriggerTable: string
      read FDefaultTriggerTable write FDefaultTriggerTable;
  end;

implementation

uses
  Forms,
  LazUTF8,
  Application.ManageDatabaseObjectsUseCase;

function EllipsizeCanvasText(ACanvas: TCanvas; const AText: string; const AMaxWidth: Integer): string;
var
  Len, Lo, Hi, Mid: Integer;
  Candidate: string;
begin
  if (ACanvas = nil) or (AText = '') or (AMaxWidth <= 0) then
    Exit('');
  if ACanvas.TextWidth(AText) <= AMaxWidth then
    Exit(AText);
  if ACanvas.TextWidth('...') > AMaxWidth then
    Exit('');

  Len := UTF8Length(AText);
  Lo := 0;
  Hi := Len;
  Result := '...';
  while Lo <= Hi do
  begin
    Mid := (Lo + Hi) div 2;
    Candidate := UTF8Copy(AText, 1, Mid) + '...';
    if ACanvas.TextWidth(Candidate) <= AMaxWidth then
    begin
      Result := Candidate;
      Lo := Mid + 1;
    end
    else
      Hi := Mid - 1;
  end;
end;

function FormatCompletionCandidate(const AName, ATypeInfo: string): string;
var
  CleanType: string;
begin
  CleanType := Trim(ATypeInfo);
  if CleanType <> '' then
    Result := AName + #9 + CleanType
  else
    Result := AName;
end;

procedure SplitCompletionCandidate(const AEntry: string; out AName, ATypeInfo: string);
var
  TabPos: Integer;
begin
  TabPos := Pos(#9, AEntry);
  if TabPos > 0 then
  begin
    AName := Copy(AEntry, 1, TabPos - 1);
    ATypeInfo := Trim(Copy(AEntry, TabPos + 1, MaxInt));
  end
  else
  begin
    AName := AEntry;
    ATypeInfo := '';
  end;
end;

function UnquoteIdentifier(const AIdent: string): string;
var
  S: string;
begin
  S := Trim(AIdent);
  if (Length(S) >= 2) and (S[1] = '"') and (S[Length(S)] = '"') then
  begin
    S := Copy(S, 2, Length(S) - 2);
    S := StringReplace(S, '""', '"', [rfReplaceAll]);
  end;
  Result := Trim(S);
end;

constructor TSqlCompletionController.Create(
  AOwner: TComponent;
  const AEditor: TSynEdit;
  const AOnGetProfile: TGetCompletionProfileEvent;
  const AOnExecuteMetadataQuery: TExecuteMetadataQueryEvent
);
begin
  inherited Create(AOwner);
  FEditor := AEditor;
  FOnGetProfile := AOnGetProfile;
  FOnExecuteMetadataQuery := AOnExecuteMetadataQuery;
  FIsPopulatingCompletion := False;
  FIncludeProceduralKeywords := False;

  FCachedTables := TStringList.Create;
  FCachedTables.Sorted := True;
  FCachedTables.Duplicates := dupIgnore;

  FCachedColumns := TStringList.Create;
  FCachedColumns.OwnsObjects := True;
  FCachedColumns.CaseSensitive := False;
  FCachedColumns.Sorted := True;
  FCachedColumns.Duplicates := dupIgnore;

  FAllCompletionCandidates := TStringList.Create;
  FFilteredCandidateTypes := TStringList.Create;

  FCompletion := TSynCompletion.Create(Self);
  FCompletion.Editor := FEditor;
  FCompletion.CaseSensitive := False;
  FCompletion.Width := 420;
  FCompletion.LinesInWindow := 10;
  FCompletion.ShowSizeDrag := True;
  FCompletion.ShortCut := Menus.ShortCut(VK_SPACE, [ssCtrl]);
  FCompletion.OnExecute := @CompletionExecute;
  FCompletion.OnSearchPosition := @CompletionSearchPosition;
  FCompletion.OnPaintItem := @CompletionPaintItem;
  FCompletion.OnMeasureItem := @CompletionMeasureItem;
  FCompletion.OnKeyNextChar := @CompletionKeyNextChar;
  FCompletion.OnKeyPrevChar := @CompletionKeyPrevChar;
end;

destructor TSqlCompletionController.Destroy;
begin
  if FCompletion <> nil then
    FCompletion.Editor := nil;
  FreeAndNil(FCachedColumns);
  FreeAndNil(FFilteredCandidateTypes);
  FreeAndNil(FAllCompletionCandidates);
  FreeAndNil(FCachedTables);
  inherited Destroy;
end;

procedure TSqlCompletionController.ClearMetadataCache;
begin
  if FCachedTables <> nil then
    FCachedTables.Clear;
  if FCachedColumns <> nil then
    FCachedColumns.Clear;
  if FAllCompletionCandidates <> nil then
    FAllCompletionCandidates.Clear;
  if FFilteredCandidateTypes <> nil then
    FFilteredCandidateTypes.Clear;
end;

function TSqlCompletionController.CurrentProfile: TConnectionProfile;
begin
  if Assigned(FOnGetProfile) then
    Result := FOnGetProfile()
  else
    Result := nil;
end;

procedure TSqlCompletionController.EnsureTablesCached;
var
  Profile: TConnectionProfile;
  SQL, ProcName, CurProc, ParamName, ParamType, ParamItem, ParamsText: string;
  Res: TQueryResult;
  I, FldType: Integer;
  Row: TQueryRow;
  LoadedProcs: Boolean;

  procedure FlushProcedure;
  begin
    if CurProc <> '' then
      FCachedTables.Add(FormatCompletionCandidate(CurProc, '(' + ParamsText + ')'));
    CurProc := '';
    ParamsText := '';
  end;

  function LoadPlainObjects(const AQuerySQL: string): Boolean;
  var
    QRes: TQueryResult;
    J: Integer;
    ObjName: string;
  begin
    Result := False;
    try
      QRes := FOnExecuteMetadataQuery(AQuerySQL);
      if QRes = nil then
        Exit;
      try
        if QRes.Success and QRes.HasResultSet and (QRes.ColumnCount > 0) then
        begin
          for J := 0 to QRes.RowCount - 1 do
          begin
            ObjName := Trim(QRes.GetRow(J)[0].AsText);
            if ObjName <> '' then
              FCachedTables.Add(ObjName);
          end;
          Result := True;
        end;
      finally
        QRes.Free;
      end;
    except
      on E: Exception do
        LogException('SqlCompletionController.LoadObjects', E);
    end;
  end;

begin
  if (FCachedTables = nil) or (FCachedTables.Count > 0) then
    Exit;
  if not Assigned(FOnExecuteMetadataQuery) then
    Exit;

  Profile := CurrentProfile;
  if Profile = nil then
    Exit;

  { 1. Tabelas e views }
  if Profile.DatabaseType = dtPostgreSQL then
    SQL := 'SELECT table_name FROM information_schema.tables WHERE table_schema = current_schema() ORDER BY 1'
  else if Profile.DatabaseType = dtMariaDB then
    SQL := 'SELECT table_name FROM information_schema.tables WHERE table_schema = DATABASE() ORDER BY 1'
  else
    SQL := 'SELECT TRIM(RDB$RELATION_NAME) FROM RDB$RELATIONS WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 ORDER BY 1';

  LoadPlainObjects(SQL);

  { 2. Procedures / Functions com parâmetros de entrada }
  LoadedProcs := False;
  if Profile.DatabaseType = dtPostgreSQL then
  begin
    SQL :=
      'SELECT p.proname, COALESCE(pg_get_function_identity_arguments(p.oid), '''') ' +
      'FROM pg_proc p ' +
      'JOIN pg_namespace n ON n.oid = p.pronamespace ' +
      'WHERE n.nspname = current_schema() ' +
      'ORDER BY p.proname, p.oid';
    try
      Res := FOnExecuteMetadataQuery(SQL);
      if Res <> nil then
      begin
        try
          if Res.Success and Res.HasResultSet and (Res.ColumnCount >= 2) then
          begin
            for I := 0 to Res.RowCount - 1 do
            begin
              Row := Res.GetRow(I);
              ProcName := Trim(Row[0].AsText);
              if ProcName <> '' then
                FCachedTables.Add(FormatCompletionCandidate(ProcName, '(' + Trim(Row[1].AsText) + ')'));
            end;
            LoadedProcs := True;
          end;
        finally
          Res.Free;
        end;
      end;
    except
      on E: Exception do
        LogException('SqlCompletionController.LoadProcParams', E);
    end;

    if not LoadedProcs then
      LoadPlainObjects(
        'SELECT p.proname FROM pg_proc p ' +
        'JOIN pg_namespace n ON n.oid = p.pronamespace ' +
        'WHERE n.nspname = current_schema() ORDER BY 1'
      );
  end
  else if Profile.DatabaseType = dtMariaDB then
  begin
    SQL :=
      'SELECT ' +
      '  r.routine_name, ' +
      '  COALESCE(p.parameter_name, ''''), ' +
      '  COALESCE(p.dtd_identifier, '''') ' +
      'FROM information_schema.routines r ' +
      'LEFT JOIN information_schema.parameters p ' +
      '  ON p.specific_schema = r.routine_schema ' +
      ' AND p.specific_name = r.specific_name ' +
      ' AND p.ordinal_position > 0 ' +
      ' AND UPPER(COALESCE(p.parameter_mode, ''IN'')) IN (''IN'', ''INOUT'') ' +
      'WHERE r.routine_schema = DATABASE() ' +
      'ORDER BY r.routine_name, p.ordinal_position';
    try
      Res := FOnExecuteMetadataQuery(SQL);
      if Res <> nil then
      begin
        try
          if Res.Success and Res.HasResultSet and (Res.ColumnCount >= 3) then
          begin
            CurProc := '';
            ParamsText := '';
            for I := 0 to Res.RowCount - 1 do
            begin
              Row := Res.GetRow(I);
              ProcName := Trim(Row[0].AsText);
              if ProcName = '' then
                Continue;
              if not SameText(ProcName, CurProc) then
              begin
                FlushProcedure;
                CurProc := ProcName;
              end;
              ParamName := Trim(Row[1].AsText);
              if ParamName <> '' then
              begin
                ParamType := Trim(Row[2].AsText);
                if ParamType <> '' then
                  ParamItem := ParamName + ' ' + ParamType
                else
                  ParamItem := ParamName;
                if ParamsText <> '' then
                  ParamsText := ParamsText + ', ';
                ParamsText := ParamsText + ParamItem;
              end;
            end;
            FlushProcedure;
            LoadedProcs := True;
          end;
        finally
          Res.Free;
        end;
      end;
    except
      on E: Exception do
        LogException('SqlCompletionController.LoadProcParams', E);
    end;

    if not LoadedProcs then
      LoadPlainObjects(
        'SELECT routine_name FROM information_schema.routines WHERE routine_schema = DATABASE() ORDER BY 1'
      );
  end
  else
  begin
    SQL :=
      'SELECT ' +
      '  TRIM(p.RDB$PROCEDURE_NAME), ' +
      '  COALESCE(TRIM(pp.RDB$PARAMETER_NAME), ''''), ' +
      '  COALESCE(f.RDB$FIELD_TYPE, 0), ' +
      '  COALESCE(f.RDB$FIELD_SUB_TYPE, 0), ' +
      '  COALESCE(f.RDB$FIELD_LENGTH, 0), ' +
      '  COALESCE(f.RDB$FIELD_PRECISION, 0), ' +
      '  COALESCE(f.RDB$FIELD_SCALE, 0), ' +
      '  COALESCE(f.RDB$CHARACTER_LENGTH, 0) ' +
      'FROM RDB$PROCEDURES p ' +
      'LEFT JOIN RDB$PROCEDURE_PARAMETERS pp ' +
      '  ON pp.RDB$PROCEDURE_NAME = p.RDB$PROCEDURE_NAME ' +
      ' AND pp.RDB$PARAMETER_TYPE = 0 ' +
      'LEFT JOIN RDB$FIELDS f ' +
      '  ON f.RDB$FIELD_NAME = pp.RDB$FIELD_SOURCE ' +
      'WHERE COALESCE(p.RDB$SYSTEM_FLAG, 0) = 0 ' +
      'ORDER BY TRIM(p.RDB$PROCEDURE_NAME), pp.RDB$PARAMETER_NUMBER';
    try
      Res := FOnExecuteMetadataQuery(SQL);
      if Res <> nil then
      begin
        try
          if Res.Success and Res.HasResultSet and (Res.ColumnCount >= 8) then
          begin
            CurProc := '';
            ParamsText := '';
            for I := 0 to Res.RowCount - 1 do
            begin
              Row := Res.GetRow(I);
              ProcName := Trim(Row[0].AsText);
              if ProcName = '' then
                Continue;
              if not SameText(ProcName, CurProc) then
              begin
                FlushProcedure;
                CurProc := ProcName;
              end;
              ParamName := Trim(Row[1].AsText);
              if ParamName <> '' then
              begin
                ParamType := '';
                FldType := StrToIntDef(Trim(Row[2].AsText), 0);
                if FldType > 0 then
                  ParamType := DecodeFirebirdFieldType(
                    '',
                    FldType,
                    StrToIntDef(Trim(Row[3].AsText), 0),
                    StrToIntDef(Trim(Row[4].AsText), 0),
                    StrToIntDef(Trim(Row[5].AsText), 0),
                    StrToIntDef(Trim(Row[6].AsText), 0),
                    StrToIntDef(Trim(Row[7].AsText), 0)
                  );
                if ParamType <> '' then
                  ParamItem := ParamName + ' ' + ParamType
                else
                  ParamItem := ParamName;
                if ParamsText <> '' then
                  ParamsText := ParamsText + ', ';
                ParamsText := ParamsText + ParamItem;
              end;
            end;
            FlushProcedure;
            LoadedProcs := True;
          end;
        finally
          Res.Free;
        end;
      end;
    except
      on E: Exception do
        LogException('SqlCompletionController.LoadProcParams', E);
    end;

    if not LoadedProcs then
      LoadPlainObjects(
        'SELECT TRIM(RDB$PROCEDURE_NAME) FROM RDB$PROCEDURES WHERE COALESCE(RDB$SYSTEM_FLAG, 0) = 0 ORDER BY 1'
      );
  end;
end;

function TSqlCompletionController.GetCaretByteOffsetInSQL: Integer;
var
  Caret: TPoint;
  I: Integer;
  FullSQL: string;
begin
  Result := 1;
  if FEditor = nil then
    Exit;

  Caret := FEditor.LogicalCaretXY;
  for I := 0 to Min(Caret.Y - 2, FEditor.Lines.Count - 1) do
    Inc(Result, Length(FEditor.Lines[I]) + Length(LineEnding));
  Result := Result + Max(0, Caret.X - 1);

  FullSQL := FEditor.Lines.Text;
  if Result > Length(FullSQL) + 1 then
    Result := Length(FullSQL) + 1;
end;

function TSqlCompletionController.ExtractPrefixBeforeCaret: string;
var
  Line: string;
  EndPos, StartPos: Integer;
begin
  Result := '';
  if FEditor = nil then
    Exit;

  Line := FEditor.LineText;
  EndPos := FEditor.LogicalCaretXY.X - 1;
  if EndPos > Length(Line) then
    EndPos := Length(Line);
  if EndPos < 1 then
    Exit;

  StartPos := EndPos;
  while (StartPos >= 1) and ((Line[StartPos] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) or (Ord(Line[StartPos]) >= 128)) do
    Dec(StartPos);
  Inc(StartPos);
  if StartPos <= EndPos then
    Result := Copy(Line, StartPos, EndPos - StartPos + 1);
end;

function TSqlCompletionController.ExtractWordBeforeDot: string;
var
  Line, PrefixBefore: string;
  P, StartPos: Integer;
begin
  Result := '';
  if FEditor = nil then
    Exit;

  Line := FEditor.LineText;
  PrefixBefore := ExtractPrefixBeforeCaret;
  P := FEditor.LogicalCaretXY.X - 1 - Length(PrefixBefore);
  if P > Length(Line) then
    P := Length(Line);
  if (P >= 1) and (Line[P] = '.') then
  begin
    Dec(P);
    if (P >= 1) and (Line[P] = '"') then
    begin
      StartPos := P - 1;
      while StartPos >= 1 do
      begin
        if Line[StartPos] = '"' then
        begin
          if (StartPos > 1) and (Line[StartPos - 1] = '"') then
            Dec(StartPos, 2)
          else
            Break;
        end
        else
          Dec(StartPos);
      end;
      if (StartPos >= 1) and (Line[StartPos] = '"') then
        Result := Copy(Line, StartPos, P - StartPos + 1);
    end
    else
    begin
      StartPos := P;
      while (StartPos >= 1) and ((Line[StartPos] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) or (Ord(Line[StartPos]) >= 128)) do
        Dec(StartPos);
      Inc(StartPos);
      if StartPos <= P then
        Result := Copy(Line, StartPos, P - StartPos + 1);
    end;
  end;
end;

function TSqlCompletionController.ExtractTriggerTargetTable(const ASQL: string): string;
var
  I, Len, StartI: Integer;
  Tok, UpperTok: string;
  SawTrigger, NeedTriggerName, ExpectForTable, ExpectOnTable: Boolean;

  function ReadNextToken(out AIsWord: Boolean): string;
  var
    C: Char;
    Buf: string;
  begin
    AIsWord := False;
    Result := '';
    while I <= Len do
    begin
      C := ASQL[I];
      if C in [' ', #9, #10, #13] then
      begin
        Inc(I);
        Continue;
      end;
      if (C = '-') and (I < Len) and (ASQL[I + 1] = '-') then
      begin
        Inc(I, 2);
        while (I <= Len) and not (ASQL[I] in [#10, #13]) do
          Inc(I);
        Continue;
      end;
      if (C = '/') and (I < Len) and (ASQL[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < Len) and not ((ASQL[I] = '*') and (ASQL[I + 1] = '/')) do
          Inc(I);
        if I <= Len - 1 then
          Inc(I, 2)
        else
          I := Len + 1;
        Continue;
      end;
      if C = '''' then
      begin
        Inc(I);
        while I <= Len do
        begin
          if ASQL[I] = '''' then
          begin
            if (I < Len) and (ASQL[I + 1] = '''') then
              Inc(I, 2)
            else
            begin
              Inc(I);
              Break;
            end;
          end
          else
            Inc(I);
        end;
        Result := '''''';
        Exit;
      end;
      if C = '"' then
      begin
        Buf := '';
        Inc(I);
        while I <= Len do
        begin
          if ASQL[I] = '"' then
          begin
            if (I < Len) and (ASQL[I + 1] = '"') then
            begin
              Buf := Buf + '"';
              Inc(I, 2);
            end
            else
            begin
              Inc(I);
              Break;
            end;
          end
          else
          begin
            Buf := Buf + ASQL[I];
            Inc(I);
          end;
        end;
        AIsWord := True;
        Result := Trim(Buf);
        Exit;
      end;
      if (C in ['A'..'Z', 'a'..'z', '_', '$']) or (Ord(C) >= 128) then
      begin
        StartI := I;
        Inc(I);
        while (I <= Len) and ((ASQL[I] in ['A'..'Z', 'a'..'z', '0'..'9', '_', '$']) or (Ord(ASQL[I]) >= 128)) do
          Inc(I);
        AIsWord := True;
        Result := Copy(ASQL, StartI, I - StartI);
        Exit;
      end;
      Result := C;
      Inc(I);
      Exit;
    end;
  end;

  function ReadTableIdent(const AFirstPart: string): string;
  var
    SavedI: Integer;
    Part1, Part2: string;
    IsW: Boolean;
  begin
    Result := UnquoteIdentifier(AFirstPart);
    SavedI := I;
    Part1 := ReadNextToken(IsW);
    if Part1 = '.' then
    begin
      Part2 := ReadNextToken(IsW);
      if IsW and (Part2 <> '') then
        Result := UnquoteIdentifier(Part2);
    end
    else
      I := SavedI;
  end;

var
  IsWord: Boolean;
begin
  Result := '';
  Len := Length(ASQL);
  I := 1;
  SawTrigger := False;
  NeedTriggerName := False;
  ExpectForTable := False;
  ExpectOnTable := False;

  while I <= Len do
  begin
    Tok := ReadNextToken(IsWord);
    if Tok = '' then
      Break;
    UpperTok := UpperCase(Tok);

    if ExpectForTable then
    begin
      if IsWord then
        Result := ReadTableIdent(Tok);
      Exit;
    end;

    if ExpectOnTable then
    begin
      if IsWord then
      begin
        { Trigger de banco Firebird: ON CONNECT/DISCONNECT/TRANSACTION }
        if (UpperTok = 'CONNECT') or (UpperTok = 'DISCONNECT') or (UpperTok = 'TRANSACTION') then
          Exit('');
        Result := ReadTableIdent(Tok);
      end;
      Exit;
    end;

    if NeedTriggerName then
    begin
      if IsWord then
      begin
        { Pula eventual schema.nome_trigger no Postgres }
        while (I <= Len) do
        begin
          Tok := ReadNextToken(IsWord);
          if Tok = '.' then
            ReadNextToken(IsWord)
          else
          begin
            { Reprocessa o token lido após o nome da trigger }
            UpperTok := UpperCase(Tok);
            if UpperTok = 'FOR' then
              ExpectForTable := True
            else if UpperTok = 'ON' then
              ExpectOnTable := True
            else if (UpperTok = 'AS') or (UpperTok = 'BEGIN') or (UpperTok = 'EXECUTE') or (Tok = ';') then
              Exit;
            Break;
          end;
        end;
        NeedTriggerName := False;
      end;
      Continue;
    end;

    if not SawTrigger then
    begin
      if IsWord and (UpperTok = 'TRIGGER') then
      begin
        SawTrigger := True;
        NeedTriggerName := True;
      end;
    end
    else
    begin
      if IsWord then
      begin
        if UpperTok = 'FOR' then
          ExpectForTable := True
        else if UpperTok = 'ON' then
          ExpectOnTable := True
        else if (UpperTok = 'AS') or (UpperTok = 'BEGIN') or (UpperTok = 'EXECUTE') then
          Exit;
      end
      else if Tok = ';' then
        Exit;
    end;
  end;
end;

procedure TSqlCompletionController.LoadColumnsForTable(const ATableName: string; const ATarget: TStrings);
var
  Profile: TConnectionProfile;
  CacheKey, SQL, SafeTable: string;
  I, CacheIdx: Integer;
  CachedList, ColList: TStringList;

  function LoadColumnsFromQuery(const AQuerySQL: string; const AOutList: TStrings; const ADecodeFirebirdType: Boolean): Boolean;
  var
    Res: TQueryResult;
    J, FldType: Integer;
    Row: TQueryRow;
    ColName, ColType: string;
  begin
    Result := False;
    try
      Res := FOnExecuteMetadataQuery(AQuerySQL);
      if Res = nil then
        Exit;
      try
        if Res.Success and Res.HasResultSet and (Res.ColumnCount > 0) then
        begin
          for J := 0 to Res.RowCount - 1 do
          begin
            Row := Res.GetRow(J);
            ColName := Trim(Row[0].AsText);
            if ColName <> '' then
            begin
              ColType := '';
              if ADecodeFirebirdType and (Res.ColumnCount >= 7) then
              begin
                FldType := StrToIntDef(Trim(Row[1].AsText), 0);
                if FldType > 0 then
                  ColType := DecodeFirebirdFieldType(
                    '',
                    FldType,
                    StrToIntDef(Trim(Row[2].AsText), 0),
                    StrToIntDef(Trim(Row[3].AsText), 0),
                    StrToIntDef(Trim(Row[4].AsText), 0),
                    StrToIntDef(Trim(Row[5].AsText), 0),
                    StrToIntDef(Trim(Row[6].AsText), 0)
                  );
              end
              else if (not ADecodeFirebirdType) and (Res.ColumnCount >= 2) then
                ColType := Trim(Row[1].AsText);
              AOutList.Add(FormatCompletionCandidate(ColName, ColType));
            end;
          end;
          Result := AOutList.Count > 0;
        end;
      finally
        Res.Free;
      end;
    except
      on E: Exception do
        LogException('SqlCompletionController.LoadColumns', E);
    end;
  end;

begin
  CacheKey := UnquoteIdentifier(ATableName);
  if (CacheKey = '') or (ATarget = nil) or (not Assigned(FOnExecuteMetadataQuery)) then
    Exit;

  if (FCachedColumns <> nil) and FCachedColumns.Find(CacheKey, CacheIdx) then
  begin
    CachedList := TStringList(FCachedColumns.Objects[CacheIdx]);
    if CachedList <> nil then
    begin
      for I := 0 to CachedList.Count - 1 do
        ATarget.Add(CachedList[I]);
    end;
    Exit;
  end;

  Profile := CurrentProfile;
  if Profile = nil then
    Exit;

  SafeTable := StringReplace(CacheKey, '''', '''''', [rfReplaceAll]);
  if Profile.DatabaseType = dtPostgreSQL then
    SQL := Format(
      'SELECT a.attname, format_type(a.atttypid, a.atttypmod) ' +
      'FROM pg_attribute a ' +
      'JOIN pg_class c ON c.oid = a.attrelid ' +
      'JOIN pg_namespace n ON n.oid = c.relnamespace ' +
      'WHERE n.nspname = current_schema() AND lower(c.relname) = lower(''%s'') ' +
      '  AND a.attnum > 0 AND NOT a.attisdropped ' +
      'ORDER BY a.attnum',
      [SafeTable]
    )
  else if Profile.DatabaseType = dtMariaDB then
    SQL := Format(
      'SELECT column_name, column_type FROM information_schema.columns WHERE table_schema = DATABASE() AND LOWER(table_name) = LOWER(''%s'') ORDER BY ordinal_position',
      [SafeTable]
    )
  else
    SQL := Format(
      'SELECT ' +
      '  TRIM(rf.RDB$FIELD_NAME), ' +
      '  COALESCE(f.RDB$FIELD_TYPE, 0), ' +
      '  COALESCE(f.RDB$FIELD_SUB_TYPE, 0), ' +
      '  COALESCE(f.RDB$FIELD_LENGTH, 0), ' +
      '  COALESCE(f.RDB$FIELD_PRECISION, 0), ' +
      '  COALESCE(f.RDB$FIELD_SCALE, 0), ' +
      '  COALESCE(f.RDB$CHARACTER_LENGTH, 0) ' +
      'FROM RDB$RELATION_FIELDS rf ' +
      'LEFT JOIN RDB$FIELDS f ON f.RDB$FIELD_NAME = rf.RDB$FIELD_SOURCE ' +
      'WHERE UPPER(TRIM(rf.RDB$RELATION_NAME)) = UPPER(''%s'') ' +
      'ORDER BY rf.RDB$FIELD_POSITION',
      [SafeTable]
    );

  ColList := TStringList.Create;
  try
    if not LoadColumnsFromQuery(SQL, ColList, Profile.DatabaseType = dtFirebird) then
    begin
      if Profile.DatabaseType = dtFirebird then
      begin
        SQL := Format(
          'SELECT ' +
          '  TRIM(pp.RDB$PARAMETER_NAME), ' +
          '  COALESCE(f.RDB$FIELD_TYPE, 0), ' +
          '  COALESCE(f.RDB$FIELD_SUB_TYPE, 0), ' +
          '  COALESCE(f.RDB$FIELD_LENGTH, 0), ' +
          '  COALESCE(f.RDB$FIELD_PRECISION, 0), ' +
          '  COALESCE(f.RDB$FIELD_SCALE, 0), ' +
          '  COALESCE(f.RDB$CHARACTER_LENGTH, 0) ' +
          'FROM RDB$PROCEDURE_PARAMETERS pp ' +
          'LEFT JOIN RDB$FIELDS f ON f.RDB$FIELD_NAME = pp.RDB$FIELD_SOURCE ' +
          'WHERE UPPER(TRIM(pp.RDB$PROCEDURE_NAME)) = UPPER(''%s'') ' +
          '  AND pp.RDB$PARAMETER_TYPE = 1 ' +
          'ORDER BY pp.RDB$PARAMETER_NUMBER',
          [SafeTable]
        );
        LoadColumnsFromQuery(SQL, ColList, True);
      end
      else if Profile.DatabaseType = dtPostgreSQL then
      begin
        SQL := Format(
          'SELECT u.arg_name, COALESCE(format_type(u.arg_type, NULL), '''') ' +
          'FROM ( ' +
          '  SELECT p.proargnames, p.proargmodes, p.proallargtypes ' +
          '  FROM pg_proc p ' +
          '  JOIN pg_namespace n ON n.oid = p.pronamespace ' +
          '  WHERE n.nspname = current_schema() ' +
          '    AND lower(p.proname) = lower(''%s'') ' +
          '    AND p.proargnames IS NOT NULL ' +
          '  ORDER BY p.oid ' +
          '  LIMIT 1 ' +
          ') proc ' +
          'CROSS JOIN LATERAL unnest( ' +
          '  proc.proargnames, ' +
          '  COALESCE(proc.proargmodes, ARRAY[]::char[]), ' +
          '  COALESCE(proc.proallargtypes, ARRAY[]::oid[]) ' +
          ') WITH ORDINALITY AS u(arg_name, arg_mode, arg_type, ord) ' +
          'WHERE COALESCE(u.arg_name, '''') <> '''' ' +
          '  AND u.arg_mode IN (''o'', ''b'', ''t'') ' +
          'ORDER BY u.ord',
          [SafeTable]
        );
        if not LoadColumnsFromQuery(SQL, ColList, False) then
        begin
          SQL := Format(
            'SELECT a.attname, format_type(a.atttypid, a.atttypmod) ' +
            'FROM pg_proc p ' +
            'JOIN pg_namespace n ON n.oid = p.pronamespace ' +
            'JOIN pg_type t ON t.oid = p.prorettype ' +
            'JOIN pg_attribute a ON a.attrelid = t.typrelid ' +
            'WHERE n.nspname = current_schema() ' +
            '  AND lower(p.proname) = lower(''%s'') ' +
            '  AND t.typrelid <> 0 ' +
            '  AND a.attnum > 0 ' +
            '  AND NOT a.attisdropped ' +
            'ORDER BY a.attnum',
            [SafeTable]
          );
          LoadColumnsFromQuery(SQL, ColList, False);
        end;
      end;
    end;

    for I := 0 to ColList.Count - 1 do
      ATarget.Add(ColList[I]);

    if (ColList.Count > 0) and (FCachedColumns <> nil) then
    begin
      FCachedColumns.AddObject(CacheKey, ColList);
      ColList := nil;
    end;
  finally
    ColList.Free;
  end;
end;

procedure TSqlCompletionController.FilterCompletionList(const AFilter: string);
var
  CleanFilter, CandName, CandType, CandLower: string;
  I, MatchPos: Integer;
  PrefixMatches, SubstringMatches: TStringList;

  procedure AddFilteredEntry(const AEntry: string);
  var
    ItemName, ItemType: string;
  begin
    SplitCompletionCandidate(AEntry, ItemName, ItemType);
    FCompletion.ItemList.Add(ItemName);
    if FFilteredCandidateTypes <> nil then
      FFilteredCandidateTypes.Add(ItemType);
  end;

begin
  if FCompletion = nil then
    Exit;

  FCompletion.ItemList.BeginUpdate;
  try
    FCompletion.ItemList.Clear;
    if FFilteredCandidateTypes <> nil then
      FFilteredCandidateTypes.Clear;
    if FAllCompletionCandidates = nil then
      Exit;

    CleanFilter := LowerCase(Trim(AFilter));
    if CleanFilter = '' then
    begin
      for I := 0 to FAllCompletionCandidates.Count - 1 do
        AddFilteredEntry(FAllCompletionCandidates[I]);
      Exit;
    end;

    PrefixMatches := TStringList.Create;
    SubstringMatches := TStringList.Create;
    try
      for I := 0 to FAllCompletionCandidates.Count - 1 do
      begin
        SplitCompletionCandidate(FAllCompletionCandidates[I], CandName, CandType);
        CandLower := LowerCase(CandName);
        MatchPos := Pos(CleanFilter, CandLower);
        if MatchPos = 1 then
          PrefixMatches.Add(FAllCompletionCandidates[I])
        else if MatchPos > 1 then
          SubstringMatches.Add(FAllCompletionCandidates[I]);
      end;

      for I := 0 to PrefixMatches.Count - 1 do
        AddFilteredEntry(PrefixMatches[I]);
      for I := 0 to SubstringMatches.Count - 1 do
        AddFilteredEntry(SubstringMatches[I]);
    finally
      SubstringMatches.Free;
      PrefixMatches.Free;
    end;
  finally
    FCompletion.ItemList.EndUpdate;
  end;
end;

function TSqlCompletionController.CompletionPaintItem(
  const AKey: string;
  ACanvas: TCanvas;
  X, Y: Integer;
  Selected: Boolean;
  Index: Integer
): Boolean;
var
  OldBrushStyle: TBrushStyle;
  OldFontColor: TColor;
  OldFontStyle: TFontStyles;
  TypeText: string;
  NameW, TypeW, PaintRight, TypeX: Integer;
begin
  Result := True;
  if ACanvas = nil then
    Exit(False);

  OldBrushStyle := ACanvas.Brush.Style;
  OldFontColor := ACanvas.Font.Color;
  OldFontStyle := ACanvas.Font.Style;
  try
    TypeText := '';
    if (FFilteredCandidateTypes <> nil) and (Index >= 0) and (Index < FFilteredCandidateTypes.Count) then
      TypeText := FFilteredCandidateTypes[Index];

    ACanvas.Brush.Style := bsClear;
    ACanvas.Font.Style := [];
    if FCompletion.TheForm <> nil then
    begin
      if Selected then
        ACanvas.Font.Color := FCompletion.TheForm.TextSelectedColor
      else
        ACanvas.Font.Color := FCompletion.TheForm.TextColor;
    end;

    ACanvas.TextOut(X + 4, Y, AKey);

    if TypeText <> '' then
    begin
      NameW := ACanvas.TextWidth(AKey);
      TypeW := ACanvas.TextWidth(TypeText);
      if (FCompletion.TheForm <> nil) and (ACanvas = FCompletion.TheForm.Canvas) then
      begin
        PaintRight := FCompletion.TheForm.ClientWidth - GetSystemMetrics(SM_CXVSCROLL) - FCompletion.TheForm.DrawBorderWidth;
        if TypeText[1] = '(' then
          TypeX := X + 4 + NameW + 10
        else
          TypeX := Max(X + 4 + NameW + 14, PaintRight - TypeW - 6);
        TypeText := EllipsizeCanvasText(ACanvas, TypeText, PaintRight - TypeX - 4);
      end
      else
      begin
        if TypeText[1] = '(' then
          TypeX := X + 4 + NameW + 10
        else
          TypeX := X + 4 + NameW + 14;
      end;

      if TypeText <> '' then
      begin
        if not Selected then
          ACanvas.Font.Color := clGrayText;
        ACanvas.TextOut(TypeX, Y, TypeText);
      end;
    end;
  finally
    ACanvas.Brush.Style := OldBrushStyle;
    ACanvas.Font.Color := OldFontColor;
    ACanvas.Font.Style := OldFontStyle;
  end;
end;

function TSqlCompletionController.CompletionMeasureItem(
  const AKey: string;
  ACanvas: TCanvas;
  Selected: Boolean;
  Index: Integer
): TPoint;
var
  TypeText: string;
begin
  TypeText := '';
  if (FFilteredCandidateTypes <> nil) and (Index >= 0) and (Index < FFilteredCandidateTypes.Count) then
    TypeText := FFilteredCandidateTypes[Index];

  Result.Y := FCompletion.FontHeight;
  if TypeText <> '' then
    Result.X := 4 + ACanvas.TextWidth(AKey) + 14 + ACanvas.TextWidth(TypeText) + 8
  else
    Result.X := 4 + ACanvas.TextWidth(AKey) + 8;
end;

procedure TSqlCompletionController.AdjustCompletionWidth;
var
  MeasureCanvas: TCanvas;
  I, LimitCount, ItemW, MaxWidth: Integer;
  ItemName, ItemType: string;
begin
  if FCompletion = nil then
    Exit;

  MeasureCanvas := nil;
  if FCompletion.TheForm <> nil then
    MeasureCanvas := FCompletion.TheForm.Canvas
  else if FEditor <> nil then
    MeasureCanvas := FEditor.Canvas;

  if MeasureCanvas = nil then
  begin
    FCompletion.Width := 420;
    Exit;
  end;

  MaxWidth := 420;
  LimitCount := Min(20, FCompletion.ItemList.Count);
  for I := 0 to LimitCount - 1 do
  begin
    ItemName := FCompletion.ItemList[I];
    ItemType := '';
    if (FFilteredCandidateTypes <> nil) and (I < FFilteredCandidateTypes.Count) then
      ItemType := FFilteredCandidateTypes[I];

    ItemW := 4 + MeasureCanvas.TextWidth(ItemName) + 36;
    if ItemType <> '' then
      Inc(ItemW, 14 + MeasureCanvas.TextWidth(ItemType));
    if ItemW > MaxWidth then
      MaxWidth := ItemW;
  end;

  FCompletion.Width := Max(420, Min(760, MaxWidth));
end;

procedure TSqlCompletionController.CompletionSearchPosition(var APosition: Integer);
begin
  if FIsPopulatingCompletion then
    Exit;
  FilterCompletionList(FCompletion.CurrentString);
  if FCompletion.ItemList.Count > 0 then
    APosition := 0
  else
    APosition := -1;
end;

procedure TSqlCompletionController.CompletionExecute(Sender: TObject);
const
  SqlKeywords: array[0..30] of string = (
    'SELECT', 'FROM', 'WHERE', 'AND', 'OR', 'NOT', 'IN', 'IS NULL', 'IS NOT NULL',
    'ORDER BY', 'GROUP BY', 'HAVING', 'INNER JOIN', 'LEFT JOIN', 'RIGHT JOIN', 'ON',
    'AS', 'DISTINCT', 'FIRST 100', 'LIMIT 100', 'INSERT INTO', 'VALUES',
    'UPDATE', 'SET', 'DELETE FROM', 'COUNT(*)', 'SUM(', 'AVG(', 'MIN(', 'MAX(',
    'COALESCE('
  );
  ProceduralKeywords: array[0..23] of string = (
    'BEGIN', 'END', 'DECLARE VARIABLE', 'DECLARE', 'RETURNS',
    'IF', 'THEN', 'ELSE', 'ELSIF', 'WHILE', 'DO',
    'FOR SELECT', 'INTO', 'SUSPEND', 'EXIT', 'EXCEPTION',
    'EXECUTE PROCEDURE', 'RETURNING', 'NEW.', 'OLD.',
    'PERFORM', 'RETURN', 'RETURN NEXT', 'RAISE EXCEPTION'
  );
var
  Prefix, WordBeforeDot, TargetTable, FullSQL, StmtSQL: string;
  CaretOff, I: Integer;
  Aliases: TSqlTableAliasArray;
  SeenEntries, SeenNames: TStringList;
  HostForm: TCustomForm;

  procedure AddCandidateIfNew(const AEntry: string; const AAllowOverload: Boolean);
  var
    CandName, CandInfo: string;
  begin
    SplitCompletionCandidate(AEntry, CandName, CandInfo);
    if Trim(CandName) = '' then
      Exit;
    if AAllowOverload then
    begin
      if SeenEntries.IndexOf(AEntry) < 0 then
      begin
        SeenEntries.Add(AEntry);
        if SeenNames.IndexOf(CandName) < 0 then
          SeenNames.Add(CandName);
        FAllCompletionCandidates.Add(AEntry);
      end;
    end
    else
    begin
      if SeenNames.IndexOf(CandName) < 0 then
      begin
        SeenNames.Add(CandName);
        SeenEntries.Add(AEntry);
        FAllCompletionCandidates.Add(AEntry);
      end;
    end;
  end;

begin
  if FAllCompletionCandidates = nil then
    FAllCompletionCandidates := TStringList.Create;
  if FEditor = nil then
    Exit;

  if (FCompletion <> nil) and (FCompletion.TheForm <> nil) then
  begin
    HostForm := GetParentForm(FEditor);
    if (HostForm <> nil) and (FCompletion.TheForm.PopupParent <> HostForm) then
    begin
      FCompletion.TheForm.PopupMode := pmExplicit;
      FCompletion.TheForm.PopupParent := HostForm;
    end;
  end;

  FIsPopulatingCompletion := True;
  try
    FAllCompletionCandidates.Clear;
    Prefix := ExtractPrefixBeforeCaret;
    FullSQL := FEditor.Lines.Text;
    CaretOff := GetCaretByteOffsetInSQL;
    WordBeforeDot := ExtractWordBeforeDot;

    if WordBeforeDot <> '' then
    begin
      if SameText(WordBeforeDot, 'NEW') or SameText(WordBeforeDot, 'OLD') then
      begin
        TargetTable := ExtractTriggerTargetTable(FullSQL);
        if TargetTable = '' then
          TargetTable := FDefaultTriggerTable;
        if TargetTable <> '' then
          LoadColumnsForTable(TargetTable, FAllCompletionCandidates);
      end;

      if FAllCompletionCandidates.Count = 0 then
      begin
        TargetTable := ResolveSqlTableAlias(FullSQL, CaretOff, WordBeforeDot);
        LoadColumnsForTable(TargetTable, FAllCompletionCandidates);
        if (FAllCompletionCandidates.Count = 0) and (not SameText(TargetTable, WordBeforeDot)) then
          LoadColumnsForTable(WordBeforeDot, FAllCompletionCandidates);
      end;
    end
    else
    begin
      SeenEntries := TStringList.Create;
      SeenEntries.CaseSensitive := False;
      SeenEntries.Sorted := True;
      SeenNames := TStringList.Create;
      SeenNames.CaseSensitive := False;
      SeenNames.Sorted := True;
      try
        StmtSQL := ExtractStatementAtOffset(FullSQL, CaretOff);
        Aliases := ExtractSqlTableAliases(StmtSQL);
        for I := 0 to High(Aliases) do
        begin
          if not SameText(Aliases[I].AliasName, Aliases[I].TableName) then
            AddCandidateIfNew(Aliases[I].AliasName, False);
        end;

        EnsureTablesCached;
        for I := 0 to FCachedTables.Count - 1 do
          AddCandidateIfNew(FCachedTables[I], Pos(#9, FCachedTables[I]) > 0);

        for I := 0 to High(Aliases) do
        begin
          if SameText(Aliases[I].AliasName, Aliases[I].TableName) then
            AddCandidateIfNew(Aliases[I].AliasName, False);
        end;

        for I := Low(SqlKeywords) to High(SqlKeywords) do
          AddCandidateIfNew(SqlKeywords[I], False);
        if FIncludeProceduralKeywords then
        begin
          for I := Low(ProceduralKeywords) to High(ProceduralKeywords) do
            AddCandidateIfNew(ProceduralKeywords[I], False);
        end;
      finally
        SeenNames.Free;
        SeenEntries.Free;
      end;
    end;

    FilterCompletionList(Prefix);
    AdjustCompletionWidth;
    FCompletion.CurrentString := Prefix;
    if FCompletion.ItemList.Count > 0 then
      FCompletion.Position := 0
    else
      FCompletion.Position := -1;
  finally
    FIsPopulatingCompletion := False;
  end;
end;

procedure TSqlCompletionController.CompletionKeyNextChar(Sender: TObject);
var
  Pt: TPoint;
begin
  if FEditor = nil then
    Exit;
  Pt := FEditor.LogicalCaretXY;
  if Pt.X <= Length(FEditor.LineText) then
  begin
    Inc(Pt.X);
    FEditor.LogicalCaretXY := Pt;
  end;
  CompletionExecute(FCompletion);
end;

procedure TSqlCompletionController.CompletionKeyPrevChar(Sender: TObject);
var
  Pt: TPoint;
begin
  if FEditor = nil then
    Exit;
  Pt := FEditor.LogicalCaretXY;
  if Pt.X > 1 then
  begin
    Dec(Pt.X);
    FEditor.LogicalCaretXY := Pt;
  end;
  CompletionExecute(FCompletion);
end;

end.
